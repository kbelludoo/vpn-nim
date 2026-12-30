# ⚡ vpn-nim (Ultra-Fast Zero-GC SOCKS5 & WireGuard Mesh Node)

Port 100% nativo em **Nim 2.2** com modelo de memória ORC (`--mm:orc`) da infraestrutura de rede, VPN e proxies da VPS.
Substitui completamente o `vpn-rust` e `vpn-go` consumindo menos de 3 MB de RAM com 100% de paridade.

🌐 **GitHub Pages Dashboard:** [https://kbelludoo.github.io/vpn-nim/](https://kbelludoo.github.io/vpn-nim/)

---

## 📦 Binários Inclusos

1. **`colab-node` (Proxy SOCKS5 & Speedtest Server):**
   - Servidor RFC 1928 SOCKS5 ultra-rápido sobre `std/asyncnet` na porta 1080.
   - Suporte a conexões IPv4 e Domain Names com relay bidirecional assíncrono.
   - Servidor HTTP na porta 8080 com `/health` e `/speedtest/100mb` para benchmark de 10Gbps.
   - Consome < 3 MB de RAM sob carga contínua.

2. **`vpn-switcher` (Gerenciador de WireGuard & Mesh):**
   - Comutação instantânea de perfis (`status`, `vps`, `split`, `colab`, `ping`, `stop`).
   - Split-tunnel inteligente para jogos a 12ms direto na placa e bots roteados via VPS.
   - Benchmark de latência TCP para validação da malha.

---

## 🚀 Compilação Cruzada para Linux (via Zig)

```powershell
# Compilar colab-node
nim c --os:linux --cpu:amd64 --gcc.exe:zigcc-linux-gnu.bat --gcc.linkerexe:zigcc-linux-gnu.bat -d:ssl -d:release -o:colab-node-linux-nim colab_node.nim

# Compilar vpn-switcher
nim c --os:linux --cpu:amd64 --gcc.exe:zigcc-linux-gnu.bat --gcc.linkerexe:zigcc-linux-gnu.bat -d:ssl -d:release -o:vpn-switcher-linux-nim vpn_switcher.nim
```

## 🛠️ Deploy na VPS (systemd)

```bash
sudo cp colab-node.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now colab-node
```

## Mini IA especialista (1,58 bit)

`mini_ia.nim` é uma mini IA que entende somente do vpn-nim: não conversa e **nunca troca de rota sozinha**. A partir das latências que o próprio `ping` mede, ela sugere o perfil (vps/colab/split/manter) e ajusta timeout de ping (limite 1.000–5.000 ms) e intervalo de rechecagem (limite 30–600 s). Quem troca continua sendo o dono, com o comando de sempre. Pesos ternários -1/0/+1 empacotados 5 por byte; sem dados, sugere manter.

Log persistente: ao aprender, a mini IA anexa uma linha legível em `mini_ia.log` (`ts=<epoch> entradas=<csv normalizado> ajuste=<saída> resultado=bom|ruim pesos=<hex ternário>`), para IA ou programador ler depois; ao abrir, ela relê o log e retoma os pesos da última linha válida, sem perder o que coletou ao reiniciar. Para zerar o aprendizado, apague o `mini_ia.log` (ausente ou corrompido = pesos iniciais, sem erro). Ler o log não troca de rota; quem troca continua sendo o dono. Aprendizado ligado no `ping`: cada medição registra no log se houve timeout ou não.


