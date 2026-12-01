# Auditoria e plano: Hydra, RetroArch e cores

Data: 2026-12-01
Projeto: Targino RetroStation
Estado de referência: v1.5.23

## Conclusão atual

A instalação atual do Targino RetroStation é um complemento para uma instalação existente do Hydra. O instalador valida a presença de `hydra.exe`, mas não baixa nem executa o Hydra. O instalador também não inclui RetroArch, cores, jogos ou BIOS.

O Hydra precisa ser executado pela primeira vez para montar a estrutura ao lado do executável e baixar os emuladores que ele administra. A página oficial do Hydra informa que essa preparação ocorre na primeira execução e que o programa não distribui emuladores, jogos ou BIOS; os emuladores são obtidos diretamente dos projetos correspondentes.

O RetroArch é diferente: o executável pode ser instalado de forma portátil, mas os cores são componentes separados. A documentação oficial do Libretro informa que o RetroArch precisa de pelo menos um core para executar conteúdo e que os cores podem ser baixados pelo Core Downloader ou instalados manualmente a partir do buildbot.

## Problema de primeira execução do Hydra

Em uma instalação limpa, apenas copiar `hydra.exe` não garante que existam:

- `roms`;
- `cores`;
- diretórios de configuração;
- diretórios de saves e BIOS;
- manifestos de sistemas usados pelo catálogo do RetroStation.

O instalador deve tratar `hydra.exe` e a estrutura gerada como estados diferentes. A sequência correta é:

1. Baixar ou localizar o `hydra.exe` oficial, somente com escolha explícita do usuário.
2. Executar o Hydra uma primeira vez.
3. Aguardar ou verificar a criação da estrutura mínima.
4. Reexaminar os sistemas e jogos disponíveis.
5. Só então preparar os cores do RetroArch correspondentes aos sistemas que possuem jogos.

Não é seguro simular essa estrutura copiando diretórios vazios, porque o Hydra pode atualizar ou substituir esses dados na primeira execução.

## Arquitetura recomendada

Os componentes devem ser independentes e opcionais:

```text
Targino RetroStation
├── Hydra opcional na raiz escolhida pelo usuário
├── Sistemas
│   └── RetroArch opcional
│       ├── retroarch.exe
│       ├── cores
│       ├── info
│       ├── system
│       └── downloads
└── Dados
    ├── componentes.json
    ├── retroarch-sistemas.json
    └── hydra-bootstrap.json
```

O usuário deve poder escolher:

- preparar Hydra;
- instalar ou ignorar RetroArch;
- baixar cores automaticamente;
- manter RetroArch desativado sem apagar os arquivos;
- reativar posteriormente;
- usar apenas Hydra;
- usar RetroArch apenas para sistemas selecionados.

Desativar deve significar não oferecer o RetroArch como motor, não excluir dados e não alterar a instalação do Hydra.

## Mapeamento inicial de sistemas e cores

O mapeamento deve usar os IDs já reconhecidos pelo projeto e os sistemas encontrados na estrutura do Hydra. A primeira versão deve ser conservadora:

```text
snes       -> snes9x_libretro.dll
nes        -> mesen_libretro.dll
genesis    -> genesis_plus_gx_libretro.dll
gamegear   -> genesis_plus_gx_libretro.dll
sms        -> gearsystem_libretro.dll
gba        -> mgba_libretro.dll
gameboy    -> mgba_libretro.dll
gameboycolor-> mgba_libretro.dll
n64        -> mupen64plus_next_libretro.dll
psx        -> swanstation_libretro.dll
saturn     -> mednafen_saturn_libretro.dll
pce        -> mednafen_pce_libretro.dll
arcade     -> fbneo_libretro.dll
3do        -> opera_libretro.dll
dreamcast  -> flycast_libretro.dll
gamecube   -> dolphin_libretro.dll
```

O mapeamento deve permanecer configurável. Um core ausente deve gerar uma mensagem clara, não impedir o launcher de iniciar e não ser substituído silenciosamente por outro core.

PS2, Neo Geo e sistemas com dependências especiais devem ser tratados como casos de revisão, pois a escolha de core e BIOS não é uniforme.

## Downloads

Para RetroArch, a documentação oficial do Libretro oferece builds estáveis para Windows e informa que o pacote é portátil. O buildbot também publica pacotes separados de cores. O projeto deve:

- usar somente URLs oficiais configuradas no código;
- validar HTTPS;
- baixar para uma pasta temporária;
- verificar tamanho e SHA-256 quando houver manifesto confiável;
- extrair somente caminhos permitidos;
- nunca baixar BIOS ou ROMs;
- manter o usuário informado e permitir cancelar.

Para o Hydra, o projeto deve apontar para o site oficial e não redistribuir uma cópia dentro do instalador sem autorização do mantenedor.

## BIOS e Internet Archive

Não incluir BIOS no instalador nem hospedá-las no Internet Archive sem autorização explícita. A política do Internet Archive informa que o usuário deve garantir que o conteúdo não infringe direitos e que itens podem ser removidos após reclamações. O armazenamento pode ser gratuito para materiais elegíveis, mas isso não transforma BIOS proprietárias em conteúdo redistribuível.

O RetroStation pode verificar nomes e caminhos de BIOS ausentes, mas deve deixar a obtenção desses arquivos sob responsabilidade do usuário.

## Testes necessários

A instalação limpa deve ser testada em uma pasta isolada sem BIOS e sem ROMs reais:

1. diretório Hydra vazio ou com somente um executável de teste;
2. instalação do pacote sem sobrescrever dados existentes;
3. primeira execução do Hydra, quando possível;
4. detecção de estrutura ainda não preparada;
5. instalação opcional do RetroArch;
6. seleção de um sistema sem BIOS;
7. mensagem de BIOS ausente sem crash;
8. desativação do RetroArch;
9. reativação do RetroArch;
10. cancelamento de download e execução offline;
11. preservação dos arquivos do usuário;
12. logs suficientes para diagnóstico.

## Riscos ainda abertos

- O Hydra é código fechado e sua conclusão de primeira execução não possui, neste projeto, um marcador oficial conhecido.
- A instalação silenciosa do pacote do RetroArch precisa ser confirmada antes de automatizar; a alternativa mais segura é usar a instalação portátil oficial ou abrir o instalador para confirmação do usuário.
- Cores de sistemas diferentes podem ter requisitos de BIOS distintos.
- O launcher atual ainda monta o catálogo principalmente a partir dos manifestos e diretórios do Hydra.
- Uma nova implementação deve receber nova versão depois de testes de instalação limpa; não deve ser publicada sobrescrevendo a v1.5.23 sem revisão.

## Fontes consultadas

- Hydra oficial: https://hydrafrontend.com/
- Instalação oficial do RetroArch no Windows: https://docs.libretro.com/guides/install-windows/
- Instalação oficial de cores: https://docs.libretro.com/guides/download-cores/
- Política de direitos do Internet Archive: https://help.archive.org/help/rights/
- Upload de arquivos no Internet Archive: https://help.archive.org/help/how-to-upload-files-to-create-a-new-item-page/


## Implementação local iniciada — 2026-12-01

Foi criado `src/RetroArchComponentManager.ps1`. A camada atual fornece:

- mapa configurável de sistemas Hydra para nomes de cores Libretro;
- normalização de aliases (`gb`, `gbc`, `ps1`, `megadrive`, entre outros);
- detecção de sistemas observando `HydraRoot\roms`;
- relatório de estado com Hydra presente, RetroArch presente, cores presentes e cores ausentes;
- URLs oficiais para o instalador estável do RetroArch e para os pacotes de cores;
- download temporário de arquivos, com TLS 1.2 e User-Agent identificável;
- instalação individual de um core a partir de ZIP, sem tocar em ROMs ou BIOS;
- ativação/desativação persistente do fallback em `Dados\retroarch-fallback.json`;
- marcador `Dados\hydra-bootstrap.json` quando o Hydra precisa ser iniciado pela primeira vez.

`src\HydraStartup.ps1` passou a carregar o gerenciador quando disponível e, quando `Exe` estiver vazio, procurar primeiro por `Sistemas\RetroArch\retroarch.exe`. O fallback antigo externo permanece somente como compatibilidade retroativa; a instalação nova não deve depender dele.

### Teste de instalação sintética

Foi criada a pasta isolada:

`C:\Users\Targino\Documents\Codex\work\RetroStation-ZeroTest-20261201`

Ela contém apenas um `hydra.exe` copiado para teste controlado, diretórios vazios `roms\snes`, `roms\psx`, `bios`, `RetroArch\cores` e `Data`. Nenhuma ROM ou BIOS foi incluída.

Resultado observado:

- `SYSTEMS=psx,snes` — detecção por diretório funcionou;
- `HYDRA_PRESENT=True` — executável foi detectado;
- `RETROARCH_PRESENT=False` — ausência foi reportada sem crash;
- `MISSING_CORES=psx,snes` — dependências de cores foram reportadas individualmente;
- `BIOS_DIR_EXISTS=True` — a presença do diretório vazio não foi confundida com BIOS válida;
- todos os scripts PowerShell passaram pela análise sintática.

O primeiro teste foi inicialmente bloqueado pela ExecutionPolicy padrão do Windows; repetido com `powershell.exe -ExecutionPolicy Bypass`, que é o modo do instalador, passou. Ainda falta testar o primeiro lançamento real do Hydra com confirmação do usuário, pois isso pode baixar emuladores e alterar a estrutura local. A função está preparada, mas não foi executada automaticamente no teste para evitar download ou alteração não confirmada.

### Pendências antes de uma nova release

1. Integrar uma tela/assistente de componentes ao instalador ou ao launcher para o usuário escolher Hydra, RetroArch, cores e ativação.
2. Definir como esperar a conclusão da primeira execução do Hydra sem presumir que o processo terminou apenas porque foi iniciado.
3. Validar o formato e o hash dos ZIPs de core antes de instalação em produção.
4. Testar o instalador compilado em uma cópia limpa, não apenas as funções isoladas.
5. Mostrar uma mensagem de BIOS ausente no fluxo de abertura de jogos, sem crash.
6. Compilar um pacote de teste com o novo arquivo e somente depois decidir a versão de release. A v1.5.23 publicada não foi sobrescrita.


## Implementação do assistente no instalador — 2026-12-01

O instalador offline foi ampliado sem alterar a transação existente de instalação. A janela agora oferece opções explícitas:

- preparar o Hydra na primeira execução;
- baixar o instalador portátil oficial do RetroArch;
- baixar somente os cores correspondentes aos diretórios encontrados em `HydraRoot\roms`;
- continuar usando o launcher sem RetroArch quando as opções forem desmarcadas.

A opção de preparação do Hydra inicia `hydra.exe` somente quando o usuário a marca. O instalador espera até 20 segundos pela criação de `roms` e `cores`, grava `Dados\hydra-bootstrap.json` e não considera a ausência imediata desses diretórios um crash. A conclusão real da preparação continua dependente do próprio Hydra e pode exigir nova verificação.

A opção de RetroArch baixa o instalador oficial para `TarginoRetroStation\Sistemas\RetroArch\downloads`. Ele não é executado silenciosamente. A opção de cores baixa ZIPs individuais, abre o ZIP, confirma que o DLL esperado existe, extrai apenas esse DLL para `Sistemas\RetroArch\cores` e registra o SHA-256 recebido em `Dados\componentes.json`. Esse hash é uma evidência de integridade do arquivo recebido, não uma assinatura independente: antes de uma release pública ainda é recomendável adicionar uma tabela de hashes oficiais verificados.

O arquivo `Dados\componentes.json` registra Hydra presente, Hydra preparado, RetroArch baixado, RetroArch habilitado, sistemas encontrados, cores ausentes e hashes dos downloads. RetroArch somente é considerado habilitado quando `retroarch.exe` existir dentro da pasta gerenciada; baixar o instalador não o executa nem ativa o fallback sozinho.

`HydraStartup.ps1` agora avisa quando o sistema selecionado possui requisitos comuns de BIOS e nenhum nome conhecido foi encontrado em `hydraRoot\bios`. A mensagem informa que a BIOS deve ser obtida legalmente e que o RetroStation não baixa BIOS. O aviso não interrompe o launcher e não afirma que a ausência foi provada, pois alguns jogos e versões de core possuem requisitos diferentes.

### Builds e instalação compilada

Foi compilado um pacote completo temporário com 45 arquivos, preservando a pasta `dist` e os artefatos publicados da v1.5.23. O build passou e a instalação por `--extract-only` em:

`C:\Users\Targino\Documents\Codex\work\RetroStation-CSharpInstallTest-final`

passou com código 0. O pacote instalado continha `RetroArchComponentManager.ps1` e produziu:

- Hydra presente: verdadeiro;
- RetroArch presente: falso;
- sistema sintético detectado: `snes`;
- core ausente reportado: `snes`;
- crash: não ocorreu.

### Teste de download real

Foi tentado um teste isolado com `roms\snes` e chamada direta ao método de instalação, solicitando o ZIP oficial `snes9x_libretro.dll.zip`. Também foi testada a URL oficial do instalador estável do RetroArch. Ambos falharam antes de receber o conteúdo com `A conexão subjacente estava fechada: Erro inesperado em um recebimento`, mesmo após forçar TLS 1.2. A falha também foi reproduzida com requisição HEAD separada às duas URLs.

Isso impede declarar que o download real foi validado neste ambiente. O código já valida que o ZIP abre e que contém o DLL correto, mas ainda não houve confirmação positiva de download por causa da conectividade do buildbot. Não foi gerada nem publicada uma nova release por causa dessa pendência.

### Estado de continuidade antes do reteste

Este registro descreve a tentativa anterior, que falhou por conectividade naquele momento. O reteste e a verificação dos hashes estão documentados abaixo.

## Reteste de downloads e verificação de integridade — 2026-12-01

As URLs oficiais do buildbot responderam `HTTP 200`. A falha de TLS observada anteriormente não se reproduziu. O método real `PrepareComponents` foi invocado em uma instalação sintética isolada, com Windows PowerShell 5.1, TLS 1.2 e `WebClient`, os mesmos componentes usados pelo instalador.

### Artefatos e hashes aprovados

| Artefato | Bytes | SHA-256 | Verificação |
|---|---:|---|---|
| `RetroArch-Win64-setup.exe` estável 1.22.2 | 209037907 | `bb2b95329542d98d951bb381c0dd57e803d846242878895f12d374b87201c1c9` | NSIS validado com 7-Zip; hash fixado no instalador |
| `RetroArch.7z` portátil 1.22.2 | 202509078 | `b2139b1d0f9d4526dc6b5ce23cbb3efdc766096fa6f2c3df016818b486ac6372` | arquivo validado e extraído; `retroarch.exe --version` encerrou com código 0 e informou 1.22.2 |
| `snes9x_libretro.dll.zip` nightly | 1390375 | `d23f1d6f05c61cdc358327b2410d267465a1144f51fee9ad899887fd44182b6b` | ZIP íntegro; contém o DLL esperado |
| `snes9x_libretro.dll.sig` | 140 | `db6c54f8d26629bc84d5b836d09b2e8654944f6adc054e2ccbfce33dfc78dc72` | assinatura ECDSA oficial válida para o DLL |
| `snes9x_libretro.dll` extraído | 3955712 | `b4dd5ab9d45d4cc239f1f25de1da56bb7cf6d22a7b86b85d8f907fbc2b09b55e` | SHA-256 confere com a assinatura; ID da chave `d28989b6af403a92` |

O executável do instalador do RetroArch não possui Authenticode (`NotSigned`). A política de segurança do RetroArch informa que os binários do frontend e dos cores não são assinados. O instalador agora fixa o SHA-256 observado para a URL estável 1.22.2; uma mudança dos bytes fará o download ser recusado. Para o core nightly, o instalador baixa o `.sig` e confere nome, build time, ID da chave, SHA-256 do DLL e assinatura ECDSA antes de copiar o DLL. O ZIP não é instalado: somente o DLL validado é copiado.

### Integração e resultado

- `Installer.PrepareComponents` foi compilado a partir do código atual e invocado diretamente numa instalação sintética com `roms\snes`. Ele baixou o instalador, o ZIP e o `.sig`, registrou os três SHA-256 em `Dados\componentes.json`, detectou `snes`, instalou o core e manteve `RetroArchEnabled=false` porque `retroarch.exe` ainda não havia sido instalado.
- Uma cópia do DLL com um byte alterado foi recusada pelo verificador C# (`TamperRejected=true`).
- `Install-RetroArchCore` do gerenciador PowerShell instalou o mesmo core, reportou `MissingCores=[]` e também recusou a cópia alterada.
- O pacote portátil 1.22.2 foi extraído em pasta isolada; com o core validado, o estado reportou RetroArch presente, sistema `snes` presente e nenhum core ausente. Nenhuma ROM ou BIOS foi usada.
- O instalador `.exe` foi baixado e seu arquivo NSIS passou no teste do 7-Zip. O pacote portátil extraído foi usado para o smoke test do executável.

### Situação da release

A validação de download, hash, assinatura do core e extração portátil passou. O fluxo gráfico completo do instalador não foi automatizado; a rotina real `PrepareComponents` foi testada diretamente. A `v1.5.23` publicada não foi modificada. O candidato local está descrito a seguir e não foi publicado.

## Candidato local v1.5.24 — 2026-12-01

Após as validações, o projeto foi versionado para `1.5.24` e compilado em:

`C:\Users\Targino\Documents\Codex\2026-12-01\de\outputs\TarginoRetroStation-1.5.24-candidate`

O build gerou `TarginoRetroStation-1.5.24-Setup.exe`, `TarginoRetroStation-1.5.24-WebSetup.exe` e `TarginoRetroStation-1.5.24-Arquivos.zip`, com 45 arquivos no pacote offline. A versão interna do Setup é `1.5.24`.

### Verificações do candidato

- O `Setup.exe --extract-only` foi executado em uma pasta isolada e saiu com código 0. A instalação resultante contém 47 arquivos, inclui `RetroArchComponentManager.ps1` com o verificador de assinatura e manteve `RetroArchEnabled=false` sem `retroarch.exe`.
- O ZIP offline passou no teste de integridade do 7-Zip.
- O `PrepareComponents` do próprio `Setup.exe` candidato foi invocado em Windows PowerShell 5.1 com as opções RetroArch e core selecionadas. Ele baixou os três arquivos, registrou os hashes da tabela acima, detectou `snes`, instalou o core assinado, não reportou cores ausentes e manteve RetroArch desativado enquanto `retroarch.exe` ainda não estava instalado.
- Uma cópia do core do candidato com um byte alterado foi recusada pelo verificador.

O pacote web foi compilado, mas não foi publicado nem apontado para uma release inexistente. A pasta `dist` e a release publicada `v1.5.23` foram preservadas. O candidato `v1.5.24` permanece local para revisão antes de qualquer publicação.

Fontes primárias da assinatura e da política de binários:

- https://github.com/libretro/RetroArch/blob/master/core_signature.h
- https://github.com/libretro/RetroArch/blob/master/core_signing_keys.h
- https://github.com/libretro/RetroArch/blob/master/tools/core_sign.py
- https://github.com/libretro/RetroArch/security
