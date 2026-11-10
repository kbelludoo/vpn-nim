import std/[asyncnet, asyncdispatch, asynchttpserver, os, strutils, json, times]

var activeSocksConns: int = 0
var totalBytesServed: int64 = 0

proc relayStream(src, dst: AsyncSocket) {.async.} =
  try:
    while true:
      let data = await src.recv(8192)
      if data.len == 0:
        break
      await dst.send(data)
      totalBytesServed += data.len
  except CatchableError:
    discard

proc handleSocks5(client: AsyncSocket) {.async.} =
  defer:
    client.close()
    activeSocksConns.dec()

  activeSocksConns.inc()

  # 1. Handshake inicial
  let verHeader = await client.recv(2)
  if verHeader.len < 2 or verHeader[0] != '\x05':
    return

  let nmethods = verHeader[1].ord
  let methods = await client.recv(nmethods)
  if methods.len < nmethods:
    return

  # Responde aceitando método 0x00 (No authentication required)
  await client.send("\x05\x00")

  # 2. Requisição de conexão (CONNECT)
  let reqHeader = await client.recv(4)
  if reqHeader.len < 4 or reqHeader[0] != '\x05' or reqHeader[1] != '\x01':
    # Apenas suporta CONNECT (0x01)
    await client.send("\x05\x07\x00\x01\x00\x00\x00\x00\x00\x00") # Command not supported
    return

  let atyp = reqHeader[3]
  var targetHost = ""

  case atyp
  of '\x01': # IPv4 (4 bytes)
    let ipBytes = await client.recv(4)
    if ipBytes.len < 4: return
    targetHost = $(ipBytes[0].ord) & "." & $(ipBytes[1].ord) & "." & $(ipBytes[2].ord) & "." & $(ipBytes[3].ord)
  of '\x03': # Domain name (1 byte length + domain)
    let lenByte = await client.recv(1)
    if lenByte.len < 1: return
    let domainLen = lenByte[0].ord
    targetHost = await client.recv(domainLen)
    if targetHost.len < domainLen: return
  else:
    await client.send("\x05\x08\x00\x01\x00\x00\x00\x00\x00\x00") # Address type not supported
    return

  let portBytes = await client.recv(2)
  if portBytes.len < 2: return
  let targetPort = (portBytes[0].ord shl 8) or portBytes[1].ord

  # 3. Conecta ao destino remoto
  var remote: AsyncSocket
  try:
    remote = newAsyncSocket()
    await remote.connect(targetHost, Port(targetPort))
  except CatchableError:
    await client.send("\x05\x05\x00\x01\x00\x00\x00\x00\x00\x00") # Connection refused
    return

  # Responde sucesso (0x00)
  await client.send("\x05\x00\x00\x01\x00\x00\x00\x00\x00\x00")

  # 4. Relay bidirecional assíncrono
  asyncCheck relayStream(remote, client)
  await relayStream(client, remote)
  remote.close()

proc startSocksServer(port: int) {.async.} =
  let server = newAsyncSocket()
  server.setSockOpt(OptReuseAddr, true)
  server.bindAddr(Port(port))
  server.listen()
  echo "⚡ [SOCKS5] Servidor proxy ativo em 0.0.0.0:", port

  while true:
    let client = await server.accept()
    asyncCheck handleSocks5(client)

proc startHttpServer(port: int, socksPort: int) {.async.} =
  var server = newAsyncHttpServer()
  let startTime = epochTime()

  proc cb(req: Request) {.async, gcsafe.} =
    let path = req.url.path
    var headers = newHttpHeaders([
      ("Access-Control-Allow-Origin", "*"),
      ("Content-Type", "application/json; charset=utf-8")
    ])

    if path == "/health":
      let uptime = int(epochTime() - startTime)
      let body = %*{
        "status": "ok",
        "service": "colab-node-nim",
        "engine": "Native Nim 2.2 ORC",
        "socks_port": socksPort,
        "active_connections": activeSocksConns,
        "total_bytes_served": totalBytesServed,
        "uptime_sec": uptime
      }
      await req.respond(Http200, $body, headers)
      return

    if path == "/speedtest/100mb":
      headers["Content-Type"] = "application/octet-stream"
      headers["Content-Disposition"] = "attachment; filename=\"speedtest-100mb.bin\""
      # Transmite bloco de 100MB em chunks
      let chunk = repeat("0123456789abcdef", 4096) # 64 KB
      var body = ""
      for _ in 1..1600:
        body.add(chunk)
      await req.respond(Http200, body, headers)
      return

    headers["Content-Type"] = "text/html; charset=utf-8"
    let html = """<!DOCTYPE html>
    <html><head><meta charset="utf-8"><title>Colab Node Nim (Zero-GC)</title></head>
    <body style="background:#0b0f17; color:#f0f6fc; font-family:monospace; padding:30px;">
      <h2>⚡ COLAB 10G VPN & SOCKS5 NODE (NIM NATIVO)</h2>
      <p>Proxy SOCKS5: <b>0.0.0.0:""" & $socksPort & """</b></p>
      <p>Endpoints: <a href="/health" style="color:#38bdf8;">/health</a> | <a href="/speedtest/100mb" style="color:#38bdf8;">/speedtest/100mb</a></p>
    </body></html>"""
    await req.respond(Http200, html, headers)

  echo "🌐 [HTTP Node] Servidor de telemetria ativo em http://0.0.0.0:", port
  await server.serve(Port(port), cb, "0.0.0.0")

proc main() =
  echo "================================================================================"
  echo "       ⚡ COLAB 10G VPN & SOCKS5 PROXY NODE — NIM NATIVO (ZERO-GC) ⚡          "
  echo "                 RFC 1928 SOCKS5 • HTTP Health • 10Gbps Engine                  "
  echo "================================================================================"

  let socksPort = try: parseInt(getEnv("SOCKS_PORT", "1080")) except CatchableError: 1080
  let httpPort = try: parseInt(getEnv("HTTP_PORT", "8080")) except CatchableError: 8080

  asyncCheck startSocksServer(socksPort)
  asyncCheck startHttpServer(httpPort, socksPort)

  runForever()

when isMainModule:
  main()
