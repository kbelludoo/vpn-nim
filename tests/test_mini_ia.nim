import std/[unittest, os, strutils]
import ../mini_ia

suite "mini IA vpn":
  test "empacotamento ternario sem erro":
    let bytes = novaMiniIaVpn().pesosEmpacotados()
    check bytes.len == 3  # 12 pesos, 5 por byte
    check desempacotarTernario(bytes, 12) ==
      @[-1, 1, 0, -1, 1, -1, 0, -1, 0, 0, -1, 1]
  test "sem dados sugere manter":
    let a = novaMiniIaVpn().ajustar(MedidasVpn(
      latenciaVpsMs: -1, latenciaColabMs: -1, latenciaDnsMs: -1))
    check a.perfilSugerido == "manter"
    check a.timeoutPingMs == 2_000
    check a.rechecagemSec == 300
  test "vps rapida sugere vps, sem trocar sozinha":
    let a = novaMiniIaVpn().ajustar(MedidasVpn(
      latenciaVpsMs: 15, latenciaColabMs: 280, latenciaDnsMs: 20))
    check a.perfilSugerido == "vps"
  test "timeouts sobem timeout e apertam rechecagem no limite":
    let a = novaMiniIaVpn().ajustar(MedidasVpn(
      latenciaVpsMs: -1, latenciaColabMs: -1, latenciaDnsMs: -1,
      timeoutsRecentes: 99))
    check a.timeoutPingMs <= 5_000
    check a.rechecagemSec >= 30
  test "aprendizado muda a saida":
    var ia = novaMiniIaVpn()
    let m = MedidasVpn(latenciaVpsMs: 250, latenciaColabMs: 250,
                       latenciaDnsMs: 250, timeoutsRecentes: 5)
    let antes = ia.ajustar(m).perfilSugerido
    ia.aprender(m, saida = 2, funcionou = false)
    ia.aprender(m, saida = 2, funcionou = false)
    check ia.ajustar(m).perfilSugerido != antes
  test "log persistente: aprender grava e carregar retoma":
    let log = getTempDir() / "mini_ia_log_test_vpn-nim.log"
    removeFile(log)
    var ia = carregarMiniIaVpn(log)  # ausente = iniciais, sem crash
    check ia.pesos == novaMiniIaVpn().pesos
    let m = MedidasVpn(latenciaVpsMs: 300, latenciaColabMs: 300, timeoutsRecentes: 5)
    ia.aprender(m, saida = 2, funcionou = false)
    ia.aprender(m, saida = 2, funcionou = false)
    let conteudo = readFile(log)
    check conteudo.contains("ts=")
    check conteudo.contains("entradas=")
    check conteudo.contains("ajuste=2")
    check conteudo.contains("resultado=ruim")
    check conteudo.contains("pesos=")
    let retomada = carregarMiniIaVpn(log)
    check retomada.pesos == ia.pesos
    check retomada.ajustar(m).perfilSugerido == ia.ajustar(m).perfilSugerido
    writeFile(log, conteudo & "linha corrompida pesos=zz\n")
    check carregarMiniIaVpn(log).pesos == ia.pesos
    removeFile(log)
  test "loop ligado: ping sem timeout grava log bom":
    let log = getTempDir() / "mini_ia_loop_vpn.log"
    removeFile(log)
    var ia = carregarMiniIaVpn(log)
    let m = MedidasVpn(latenciaVpsMs: 40, latenciaDnsMs: 20, timeoutsRecentes: 0)
    discard ia.ajustar(m)  # mesmo caminho do cmdPing
    ia.aprender(m, saida = 2, funcionou = true)
    check readFile(log).contains("resultado=bom")
    check carregarMiniIaVpn(log).pesos == ia.pesos
    removeFile(log)
