<div align="center">

![Targino RetroStation](assets/apresentacao.png)

# Targino RetroStation

**Sua biblioteca. Seu controle. Seu jeito de jogar.**

Complemento visual para o **Hydra Frontend** — biblioteca por sistemas com logos oficiais, capas automáticas, busca, favoritos, música ambiente e modo Big Picture.

[![Versão](https://img.shields.io/github/v/release/timtompel/TarginoRetroStation?label=vers%C3%A3o&color=00b4dc)](https://github.com/timtompel/TarginoRetroStation/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/timtompel/TarginoRetroStation/total?label=downloads&color=2ea44f)](https://github.com/timtompel/TarginoRetroStation/releases)
![Windows](https://img.shields.io/badge/Windows-x64-0078d4)
![Hydra](https://img.shields.io/badge/requer-Hydra%20Frontend-8a2be2)

Versão atual: **1.5.30**

[⬇️ Baixar a versão mais recente](https://github.com/timtompel/TarginoRetroStation/releases/latest) · [📖 Manual](docs/Manual.html) · [▶️ Canal no YouTube](https://www.youtube.com/@targino.socialmedia)

</div>

---

## ✨ Destaques

- 🎮 **20 sistemas** com logos oficiais grandes no carrossel: 3DO, Arcade, Atari 2600, Dreamcast, Game Boy, Game Boy Advance, Game Boy Color, GameCube, Game Gear, Master System, Mega Drive, Mega-CD, Neo Geo, Nintendo 64, NES, PC Engine, PlayStation, PlayStation 2, Saturn e Super Nintendo
- 🖼️ **Capas automáticas** — busca no Libretro e, se o servidor cair, no GitHub, sem você fazer nada
- 🎬 **Abertura TR em 1080p** e identidade visual própria
- ⌨️🕹️ **Rodapé inteligente** — detecta se você está no teclado ou no joystick e troca os comandos sozinho
- 🔍 Busca instantânea, favoritos, recentes e filtros
- 🎵 Música ambiente que pausa quando o jogo abre
- 🔄 **Atualização automática assinada** (RSA-SHA256) — só releases estáveis oficiais
- 🛠️ Assistente opcional que prepara o Hydra e baixa RetroArch e cores da fonte oficial, com assinatura conferida

## 📥 Como instalar

1. Instale e prepare o [Hydra oficial](https://hydrafrontend.com/) em uma pasta gravável
2. Baixe um dos instaladores em [Releases](https://github.com/timtompel/TarginoRetroStation/releases/latest):
   - **SetupInno** — assistente em português com Termo de Uso (recomendado)
   - **Setup** — pacote completo, funciona offline
   - **WebSetup** — instalador pequeno que baixa e verifica a versão mais recente
3. Selecione a pasta que contém `hydra.exe` e conclua
4. Abra pelo atalho **Targino RetroStation** e jogue

> Seus jogos, saves, capas e configurações são preservados ao atualizar.

## ⚠️ Importante

- **Não distribuímos** Hydra, jogos, ROMs, BIOS, cores, músicas ou saves — forneça os seus próprios arquivos
- Somente sistemas com jogos reconhecidos aparecem na biblioteca
- Não desative o antivírus para instalar; o instalador ainda não possui certificado Authenticode, então o Windows pode exibir um aviso
- O Targino RetroStation é um complemento usado **com permissão do autor do Hydra**, sem alterar nem redistribuir o projeto dele
- O RetroArch é código aberto e, quando o assistente é usado, vem da fonte oficial do Libretro
- Capas e logos pertencem aos respectivos titulares e são usados apenas para identificar sistemas e jogos

## 🔁 Se o Hydra atualizar

O lançamento direto só é aplicado na versão do Hydra reconhecida pelo programa. Se o Hydra atualizar, nada quebra: os jogos abrem pelo RetroArch diretamente até uma nova versão do RetroStation reconhecer o Hydra novo. Detalhes no [manual](docs/Manual.html).

## 🎛️ Controles

| Ação | Joystick | Teclado |
|---|---|---|
| Abrir / Jogar | **A** | **Enter** |
| Ficha do jogo | **X** | **D** |
| Menu / Filtros | **Y** | **F** |
| Ações | **Select** | **Tab** |
| Voltar / Sistemas | **B** | **Esc** |
| Ajuda | — | **F2** |

## 🔄 Atualizações

Canal exclusivo `timtompel/TarginoRetroStation`. Apenas releases estáveis `vX.Y.Z`, com manifesto assinado e hash/tamanho do instalador verificados. A verificação é diária em segundo plano e a instalação exige sua confirmação. Verificação manual em **Filtros → Verificar atualizações do RetroStation…**.

## 🧑‍💻 Compilar

Windows x64, Windows PowerShell 5.1 e compilador C# do .NET Framework 4.x:

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File installer/Build.ps1
```

A chave pública de atualização fica em `src/UpdatePublicKey.xml`; a chave privada do publicador é protegida por DPAPI e nunca faz parte deste projeto ou das releases.

## 🙏 Créditos

Projeto por **Emmanuel Targino** — [Targino.SocialMedia no YouTube](https://www.youtube.com/@targino.socialmedia): tecnologia, IA e jogos retrô.

Hydra, RetroArch, capas e logos pertencem aos respectivos autores e titulares.

---

<div align="center">

**Tecnologia • IA • Jogos Retro**

</div>
