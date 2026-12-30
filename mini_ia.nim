## Mini IA especialista somente do vpn-nim: nao conversa e NUNCA
## troca de rota sozinha. So sugere perfil a partir das latencias
## que o proprio programa mede e ajusta timeout de ping e
## intervalo de rechecagem dentro de limite com numero. Quem
## troca continua sendo o dono, com o comando switch de sempre.
## Pesos ternarios -1/0/+1 (1,58 bit), empacotados 5 por byte.
import std/math
when not defined(js):
  import std/[os, strutils, times]

const Entradas = 4
const Saidas = 3  # 0 vps, 1 colab, 2 split

type
  MedidasVpn* = object
    latenciaVpsMs*: int    ## -1 = timeout/desconhecida
    latenciaColabMs*: int
    latenciaDnsMs*: int
    timeoutsRecentes*: int
  AjusteVpn* = object
    perfilSugerido*: string  ## vps | colab | split | manter
    timeoutPingMs*: int      ## 1000..5000 (clamp)
    rechecagemSec*: int      ## 30..600 (clamp)
  MiniIaVpn* = object
    pesos*: array[Saidas, array[Entradas, int]]
    logPath*: string  ## "" = sem log; carregar* usa mini_ia.log

proc novaMiniIaVpn*(): MiniIaVpn =
  ## Colunas: latencia VPS, latencia Colab, latencia DNS, timeouts.
  result.pesos = [[-1, 1, 0, -1],
                  [1, -1, 0, -1],
                  [0, 0, -1, 1]]

proc latNorm(ms: int): float =
  if ms < 0: 0.5 else: clamp(ms.float / 300.0, 0.0, 1.0)

proc normalizar(m: MedidasVpn): array[Entradas, float] =
  result[0] = latNorm(m.latenciaVpsMs)
  result[1] = latNorm(m.latenciaColabMs)
  result[2] = latNorm(m.latenciaDnsMs)
  result[3] = clamp(m.timeoutsRecentes.float / 5.0, 0.0, 1.0)

proc pontuar(ia: MiniIaVpn, saida: int,
             x: array[Entradas, float]): float =
  for i in 0 ..< Entradas:
    case ia.pesos[saida][i]
    of 1: result += x[i]
    of -1: result -= x[i]
    else: discard

proc ajustar*(ia: MiniIaVpn, m: MedidasVpn): AjusteVpn =
  let x = normalizar(m)
  var melhor = 0
  var melhorPontos = pontuar(ia, 0, x)
  for s in 1 ..< Saidas:
    let p = pontuar(ia, s, x)
    if p > melhorPontos:
      melhorPontos = p
      melhor = s
  result.perfilSugerido =
    if melhorPontos <= 0.0: "manter"
    else: ["vps", "colab", "split"][melhor]
  result.timeoutPingMs = clamp(
    2_000 + int(round(x[3] * 2_000.0)), 1_000, 5_000)
  result.rechecagemSec = clamp(
    300 - int(round(x[3] * 240.0)), 30, 600)

proc registrarLog*(ia: MiniIaVpn, m: MedidasVpn, saida: int, funcionou: bool)

proc aprender*(ia: var MiniIaVpn, m: MedidasVpn, saida: int,
               funcionou: bool) =
  if saida < 0 or saida >= Saidas: return
  let x = normalizar(m)
  let passo = if funcionou: 1 else: -1
  for i in 0 ..< Entradas:
    if x[i] >= 0.5:
      ia.pesos[saida][i] = clamp(ia.pesos[saida][i] + passo, -1, 1)
  ia.registrarLog(m, saida, funcionou)

proc empacotarTernario*(pesos: openArray[int]): seq[byte] =
  var i = 0
  while i < pesos.len:
    var valor = 0
    var potencia = 1
    for j in 0 ..< 5:
      if i + j < pesos.len:
        valor += (clamp(pesos[i + j], -1, 1) + 1) * potencia
      potencia *= 3
    result.add(byte(valor))
    i += 5

proc desempacotarTernario*(bytes: openArray[byte],
                           quantidade: int): seq[int] =
  for b in bytes:
    var valor = int(b)
    for _ in 0 ..< 5:
      if result.len >= quantidade: return
      result.add(valor mod 3 - 1)
      valor = valor div 3

proc pesosEmpacotados*(ia: MiniIaVpn): seq[byte] =
  var todos: seq[int]
  for s in 0 ..< Saidas:
    for i in 0 ..< Entradas: todos.add(ia.pesos[s][i])
  empacotarTernario(todos)

## --- Log persistente ---
## Ao aprender, anexa uma linha legivel em mini_ia.log (caminho
## em logPath) para IA ou programador ler depois; ao carregar,
## retoma os pesos da ultima linha valida, entao reiniciar nao
## perde o que ela coletou. Formato da linha:
## ts=<epoch> entradas=<csv normalizado> ajuste=<saida>
## resultado=bom|ruim pesos=<hex ternario empacotado>
## Sem segredo: so medidas normalizadas do proprio programa.
const LogPadrao* = "mini_ia.log"

when defined(js):
  proc registrarLog*(ia: MiniIaVpn, m: MedidasVpn, saida: int,
                     funcionou: bool) = discard
  proc carregarMiniIaVpn*(logPath = LogPadrao): MiniIaVpn =
    novaMiniIaVpn()
else:
  proc pesosHex(ia: MiniIaVpn): string =
    for b in ia.pesosEmpacotados():
      result.add(toHex(int(b), 2).toLowerAscii())

  proc registrarLog*(ia: MiniIaVpn, m: MedidasVpn, saida: int,
                     funcionou: bool) =
    if ia.logPath.len == 0: return
    var csv: seq[string]
    for v in normalizar(m):
      csv.add(formatFloat(v, ffDecimal, 3))
    let linha = "ts=" & $int(epochTime()) &
      " entradas=" & csv.join(",") &
      " ajuste=" & $saida &
      " resultado=" & (if funcionou: "bom" else: "ruim") &
      " pesos=" & ia.pesosHex() & "\n"
    try:
      let f = open(ia.logPath, fmAppend)
      f.write(linha)
      f.close()
    except CatchableError:
      discard  # log nunca derruba o programa

  proc carregarMiniIaVpn*(logPath = LogPadrao): MiniIaVpn =
    ## Ausente ou corrompido = pesos iniciais, sem crash.
    result = novaMiniIaVpn()
    result.logPath = logPath
    if not fileExists(logPath): return
    try:
      for linha in lines(logPath):
        let i = linha.rfind(" pesos=")
        if i < 0: continue
        let hex = linha[i + 7 .. ^1].strip()
        if hex.len != ((Saidas * Entradas + 4) div 5) * 2: continue
        var bytes: seq[byte]
        var ok = true
        for j in countup(0, hex.len - 2, 2):
          try:
            bytes.add(byte(parseHexInt(hex[j .. j + 1])))
          except ValueError:
            ok = false
            break
        if not ok: continue
        let pesos = desempacotarTernario(bytes, Saidas * Entradas)
        if pesos.len != Saidas * Entradas: continue
        var k = 0
        for s in 0 ..< Saidas:
          for e in 0 ..< Entradas:
            result.pesos[s][e] = pesos[k]
            inc k
    except CatchableError:
      discard
