# Segurança

## Como as atualizações são verificadas

- O atualizador só aceita releases estáveis deste repositório
  (`timtompel/TarginoRetroStation`), sem downgrade e sem versões de teste.
- Cada release traz um manifesto (`update.json`) assinado com RSA-SHA256.
  A chave pública fica em `src/UpdatePublicKey.xml`; a chave privada do
  publicador nunca faz parte do projeto nem das releases.
- Antes de instalar, o programa confere a assinatura do manifesto e o
  hash SHA-256 e o tamanho do instalador baixado. Se algo não conferir,
  a instalação é bloqueada.
- Os cores do RetroArch baixados pelo assistente só são instalados depois
  de conferir a assinatura oficial do Libretro.

## O que ainda não existe

- O instalador **não tem certificado Authenticode**. Por isso o Windows
  SmartScreen e alguns antivírus podem mostrar alerta ao baixar ou abrir.
  Baixe somente da página oficial de Releases deste repositório e, em caso
  de dúvida, confira o SHA-256 publicado junto à release.
  **Não desative o antivírus para instalar.**
- Não distribuímos Hydra, RetroArch, cores, jogos, BIOS, músicas ou saves.
  Cada usuário é responsável pelos arquivos que coloca na própria instalação.

## Reportar um problema

Abra uma issue neste repositório descrevendo o problema, a versão do
Targino RetroStation e os passos para reproduzir. Não inclua ROMs, BIOS,
saves, chaves ou dados pessoais no relato.
