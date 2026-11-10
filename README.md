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
