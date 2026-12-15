# Instalador profissional — Fase A (Inno Setup)

Objetivo: embalagem profissional sem trocar o programa por dentro.
O instalador atual (`installer/Setup.cs`) continua existindo como reserva
até este passar em todos os testes abaixo no PC do autor.

## Como gerar

1. Instale o Inno Setup 6: https://jrsoftware.org/isdl.php
2. Na raiz do projeto, rode:
   `powershell -ExecutionPolicy Bypass -File installer\inno\Build-InnoSetup.ps1`
3. Sai em `dist\TarginoRetroStation-<versao>-SetupInno.exe`.

## O que ele faz

- Assistente em português (inglês como alternativa), sem pedir administrador.
- Pede a pasta do Hydra já instalado e recusa pasta sem `hydra.exe`,
  explicando onde baixar o Hydra. O Hydra não vem no pacote.
- Instala em `<pasta do Hydra>\TarginoRetroStation`, como hoje.
- Atalho opcional na Área de Trabalho e no Menu Iniciar, com o ícone do projeto.
- Desinstalador no Painel de Controle / Configurações do Windows.
- **Preserva dados de quem já usa:** arquivos de `Dados` só entram se não
  existirem e nunca são apagados na desinstalação; `Midia` (capas) nem é
  tocada. Desinstalar remove o programa e deixa dados e capas na pasta.

## Checklist de teste no PC do autor (antes de qualquer release)

- [ ] Instalar numa cópia de pasta do Hydra de teste, sem administrador.
- [ ] Tentar pasta sem `hydra.exe`: precisa recusar com a mensagem certa.
- [ ] Abrir pelo atalho da Área de Trabalho e pelo Menu Iniciar.
- [ ] Instalar por cima de uma instalação atual: capas, favoritos e
      configurações precisam continuar iguais.
- [ ] Desinstalar pelo Painel de Controle: programa e atalhos somem,
      `Dados` e `Midia` continuam na pasta.
- [ ] Reinstalar depois de desinstalar: volta a funcionar com os dados.
- [ ] Conferir o aviso do SmartScreen/antivírus e anotar o comportamento.
