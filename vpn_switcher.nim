import std/[os, strutils, osproc, asyncdispatch, httpclient, times, json]
import mini_ia

const
  VpsIp = "129.153.157.17"
  ColabIp = "34.125.100.50"

proc getPublicIp(): string =
  try:
    var client = newHttpClient(timeout = 3000)
    defer: client.close()
    return client.getContent("https://api.ipify.org").strip()
  except CatchableError:
    return "Desconhecido"

proc pingTcp(host: string, port: int): int =
  let t0 = epochTime()
  try:
    when defined(windows):
      let p = startProcess("powershell", args = ["-Command", "Test-NetConnection -ComputerName " & host & " -Port " & $port & " -InformationLevel Quiet"], options = {poUsePath})
      let exitCode = p.waitForExit(2000)
      p.close()
      if exitCode == 0:
        return int((epochTime() - t0) * 1000.0)
    else:
      let p = startProcess("nc", args = ["-z", "-w", "2", host, $port], options = {poUsePath})
      let exitCode = p.waitForExit(2000)
      p.close()
      if exitCode == 0:
        return int((epochTime() - t0) * 1000.0)
  except CatchableError:
    discard
  return -1

proc cmdStatus() =
  echo "⚡ [VPN Switcher] Consultando status de conectividade..."
  let ip = getPublicIp()
  echo "🌐 IP Público Atual: ", ip
  echo "📡 Nó Oracle VPS (SP/Ashburn): ", VpsIp
  echo "🚀 Nó Google Colab 10G: ", ColabIp

proc cmdPing() =
  echo "📊 [Benchmark de Latência]"
  echo "--------------------------------------------------"
  let tVps = pingTcp(VpsIp, 22)
  echo "• Oracle VPS (Ashburn): ", (if tVps >= 0: $tVps & " ms" else: "Timeout/Bloqueado")
  
  let tDns = pingTcp("1.1.1.1", 53)
  echo "• Cloudflare DNS (1.1.1.1): ", (if tDns >= 0: $tDns & " ms" else: "Timeout")

  let tGoogle = pingTcp("8.8.8.8", 53)
  echo "• Google DNS (8.8.8.8): ", (if tGoogle >= 0: $tGoogle & " ms" else: "Timeout")

  # Mini IA especialista so sugere; nunca troca de rota sozinha.
  var timeouts = 0
  for t in [tVps, tDns, tGoogle]:
    if t < 0: inc timeouts
  var iaVpn = carregarMiniIaVpn()
  let medidas = MedidasVpn(
    latenciaVpsMs: tVps, latenciaColabMs: -1,
    latenciaDnsMs: tDns, timeoutsRecentes: timeouts)
  let ajuste = iaVpn.ajustar(medidas)
  # Sinal real: ping sem timeout = bom. So aprende e sugere;
  # nunca troca de rota sozinha.
  iaVpn.aprender(medidas, saida = 2, funcionou = timeouts == 0)
  echo "🤖 Mini IA: perfil sugerido '", ajuste.perfilSugerido,
       "' (sugestao, nao troca sozinha), timeout de ping ",
       ajuste.timeoutPingMs, " ms, rechecagem em ",
       ajuste.rechecagemSec, " s"

proc cmdSwitch(profile: string) =
  echo "🔄 [VPN Switcher] Alternando para perfil: ", profile
  when defined(windows):
    let confPath = "C:\\Program Files\\WireGuard\\Data\\Configurations\\" & profile & ".conf.dpapi"
    echo "⚡ Ativando túnel WireGuard Windows: ", profile
    let p = startProcess("wireguard.exe", args = ["/installtunnelservice", profile], options = {poUsePath})
    discard p.waitForExit(3000)
    p.close()
  else:
    echo "⚡ Ativando wg-quick no Linux: ", profile
    let p = startProcess("sudo", args = ["wg-quick", "up", profile], options = {poUsePath})
    discard p.waitForExit(3000)
    p.close()
  echo "✅ Perfil ", profile, " ativado!"

proc cmdStop() =
  echo "🛑 [VPN Switcher] Desconectando todas as VPNs..."
  when defined(windows):
    let p = startProcess("powershell", args = ["-Command", "Get-Service WireGuardTunnel* | Stop-Service"], options = {poUsePath})
    discard p.waitForExit(3000)
    p.close()
  else:
    discard execCmd("sudo killall wg-quick 2>/dev/null")
  echo "✅ Túneis desconectados com sucesso."

proc printHelp() =
  echo """⚡ Native Nim High-Performance VPN Switcher (Zero-GC 2026)

Uso: vpn-switcher <comando>

Comandos disponíveis:
  status        Consulta IP público atual e conectividade dos nós
  vps / sp      Ativa perfil WireGuard da VPS (casa_sp / casa_vps)
  split         Ativa modo Split-Tunnel (jogos 12ms direto, bots via VPS)
  colab         Ativa nó Google Colab 10G
  ping          Mede latência TCP em tempo real para os nós e DNS
  stop          Desconecta todas as VPNs ativas
  help          Exibe esta ajuda
"""

proc main() =
  if paramCount() == 0:
    printHelp()
    return

  let cmd = paramStr(1).toLowerAscii()
  case cmd
  of "status": cmdStatus()
  of "vps", "sp", "oracle": cmdSwitch("casa_sp")
  of "split": cmdSwitch("casa_split")
  of "colab": cmdSwitch("colab_10g")
  of "ping", "valorant": cmdPing()
  of "stop": cmdStop()
  of "help", "-h", "--help": printHelp()
  else:
    echo "Comando desconhecido: ", cmd
    printHelp()

when isMainModule:
  main()
