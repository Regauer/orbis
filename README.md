<p align="center">
  <img src="app/logo/logo-escuro.png" width="140" alt="Logo do Orbis">
</p>

<h1 align="center">Orbis</h1>
<p align="center"><b>Desempenho para jogar. Leveza para trabalhar.</b></p>
<p align="center">
  Otimizador de PC para Windows, <b>seguro e reversível</b>, que se adapta ao hardware de cada computador.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white">
  <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE?logo=powershell&logoColor=white">
  <img src="https://img.shields.io/badge/UI-WPF%20%2F%20XAML-512BD4">
  <img src="https://img.shields.io/badge/telemetria-nenhuma-2EA043">
  <img src="https://img.shields.io/badge/licen%C3%A7a-GPL--3.0-blue">
</p>

<p align="center">
  <img src="docs/prints/01-entrada.png" width="49%">
  <img src="docs/prints/04-jogos-avancado.png" width="49%">
</p>

---

## Por que o Orbis existe

A maioria dos "otimizadores" promete milagres, esconde o que faz e às vezes deixa o PC pior.
O Orbis segue o caminho oposto:

- **Transparente:** cada mudança é explicada antes, e nada acontece sem um clique seu.
- **Reversível:** guarda backup antes de mudar algo, e o botão **Restaurar tudo** volta tudo como era.
- **Seguro:** nada de overclock, voltagem, BIOS ou prioridade "Tempo real".
- **Adaptável:** na primeira abertura analisa o computador (notebook ou desktop, memória, disco, placa de vídeo, tela) e ajusta as recomendações. Num PC sem placa dedicada, ou com placa com defeito, as opções de GPU simplesmente não mexem em nada.
- **Privado:** sem login, sem conta e sem telemetria. A internet só é usada quando você pede (atualizações, ping e teste de internet).

## Funcionalidades

### Área Jogos
| | |
|---|---|
| **Preparar para jogar** | Perfil de energia, fecha programas pesados, ajustes do Windows e vigia de temperatura, tudo com alavancas |
| **Meus jogos** | Reconhece jogos da Steam, Epic, Riot e Roblox, detecta o motor (Unreal, Unity, Source) e sugere a configuração ideal **para este PC** |
| **Perfis de energia** | Desempenho / Fresco / Normal |
| **Ventoinhas** | Acer: Auto, 50%, 70% e Máximo · Lenovo e ASUS: modos do fabricante · outros PCs: refrigeração do Windows. Só aparece o que o PC aceita, e o app do fabricante (NitroSense, Vantage, Armoury Crate…) ganha atalho quando está instalado |
| **Teste de calor** | 40 s de carga total para descobrir se o processador perde velocidade por **calor** ou por **limite de energia**, coisa que o Windows não informa |
| **Placar do PC** | Mini-benchmark de CPU e disco que guarda o histórico para comparar antes e depois |
| **Modo Avançado** | Painel técnico ao vivo: clock, uso, temperatura, RAM, canais de memória, driver de vídeo, uptime, ventoinhas |

### Área Trabalho
| | |
|---|---|
| **Deixar o PC em dia** | Limpa temporários, Lixeira, cache dos navegadores (nunca senhas, histórico ou abas) e sobras do Windows Update. Mede **antes e depois** e mostra só o que realmente saiu |
| **Drivers** | Procura no Windows Update os drivers mais novos para o PC, mostra a lista com alavancas e instala só os escolhidos, criando um ponto de restauração antes. Bloqueia drivers de hardware com defeito |
| **Raio-X** | Diz **por que** o PC está lento agora (processo pesado, memória cheia, disco no limite, calor, bateria, reinício pendente) e dá uma nota de saúde de 0 a 100 |
| **Arquivos duplicados** | Tamanho → hash parcial → SHA-256; mantém o mais antigo e manda as cópias para a Lixeira. Nunca força download de arquivos do OneDrive |
| **Ao ligar** | Quanto o PC demora para ligar e o que atrasa, segundo o próprio Windows |
| **Internet** | Mede o servidor que acha os sites (DNS) e só troca se outro for bem mais rápido |
| **Mais** | Arquivos grandes, saúde da bateria e do SSD, navegadores, inicialização, reparo do Windows (DISM/SFC), placa de vídeo app por app |

### Área Os dois
Para quem trabalha e joga no mesmo PC: **Vou jogar** prepara o computador, e **Vou trabalhar** devolve a energia e as ventoinhas ao normal e fecha a Steam, a Epic e o Riot Client.

### Impacto alto
Funções que rendem mais e têm um preço. Cada uma mostra o nível de risco (baixo, médio ou alto), o benefício, o malefício e o pior caso, sempre pergunta antes e só aparece quando serve para o PC.

| | Risco | Benefício | Malefício |
|---|---|---|---|
| **Destravar a velocidade** | baixo | Religa o turbo quando o plano do Windows limita o processador (+61% em 1 núcleo no PC de desenvolvimento) | Esquenta mais |
| **Desligar a Integridade da Memória** | **alto** | Cerca de 3 a 5% de FPS em [testes](https://www.tomshardware.com/news/windows-11-gaming-benchmarks-performance-vbs-hvci-security) [publicados](https://hothardware.com/news/default-windows-setting-choke-game-performance-on-flagship-gpus) | Menos proteção contra vírus; anti-cheats podem exigir ligada |
| **Desligar a hibernação** | baixo a médio | [Libera o arquivo de hibernação](https://learn.microsoft.com/en-us/troubleshoot/windows-client/setup-upgrade-and-drivers/disable-and-re-enable-hibernation) | Sem Hibernar e sem Inicialização Rápida |
| **Compactar o Windows** | médio | [Alguns GB](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/compact-os) em discos pequenos | Demora; pode pesar em processador fraco |
| **Desligar o índice da busca** | baixo | Alivia HD e PCs com pouca memória | Busca mais lenta |
| **Apagar versões antigas das atualizações** | **alto** | [Espaço em disco](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder) | **Não tem volta** |
| **Remover apps de fábrica** | médio | Você escolhe quais | Perde o que estava salvo neles |

### Geral
- Tema claro/escuro **ao vivo** (sem reabrir a janela), ou igual ao Windows.
- Modo Básico (simples) e Avançado (técnico).
- Configurações: abrir direto numa área, desligar animações, modo economia.
- **Verificação de integridade:** o app confere o SHA-256 dos próprios scripts e avisa se o código foi alterado.

## Capturas de tela

| Entrada | Os dois |
|---|---|
| <img src="docs/prints/01-entrada.png"> | <img src="docs/prints/02-escolha.png"> |

| Impacto alto | Aviso antes de aplicar |
|---|---|
| <img src="docs/prints/11-impacto-alto.png"> | <img src="docs/prints/12-aviso-de-risco.png"> |

| Trabalho | Jogos (avançado) |
|---|---|
| <img src="docs/prints/06-trabalho.png"> | <img src="docs/prints/04-jogos-avancado.png"> |

| Meus jogos | Drivers |
|---|---|
| <img src="docs/prints/07-meus-jogos.png"> | <img src="docs/prints/10-drivers.png"> |

| Configurações | Tema claro |
|---|---|
| <img src="docs/prints/09-configuracoes.png"> | <img src="docs/prints/05-jogos-claro.png"> |

## Como baixar e usar (passo a passo)

Não precisa saber nada de computador. São 5 passos:

1. Nesta página, clique no botão verde **`<> Code`** e depois em **Download ZIP**.
2. Abra a pasta **Downloads**, clique com o botão direito no arquivo `orbis-main.zip` e escolha **Extrair tudo…** → **Extrair**.
3. Na pasta que abriu, dê dois cliques em **`OTIMIZADOR.bat`**.
   - Se aparecer a tela azul *"O Windows protegeu o computador"*, clique em **Mais informações** → **Executar assim mesmo**. Ela aparece porque o programa é novo, não por ser perigoso.
   - Na primeira vez ele monta o `Orbis.exe` sozinho, com uma ferramenta que já vem no Windows (nada é baixado da internet). Das próximas vezes, pode abrir direto o **`Orbis.exe`**.
4. Quando o Windows perguntar se o app pode fazer alterações, clique em **Sim**.
5. Leia os [Termos de Uso](TERMOS-DE-USO.txt), aceite e escolha **Trabalho**, **Jogos** ou **Os dois**.

Antes de qualquer coisa importante (limpar, instalar, restaurar), o Orbis mostra uma janelinha explicando o que vai fazer. Se quiser desfazer tudo, use **Restaurar tudo**.

O guia completo está em [COMO-USAR.txt](COMO-USAR.txt).

> Requisitos: Windows 10 ou 11. O PowerShell 5.1 e o .NET Framework 4 já vêm no Windows.
## Destaques técnicos

- **Interface WPF em PowerShell puro:** XAML carregado com `XamlReader`, animações (`DoubleAnimation` com easing), templates próprios e tema recolorido em tempo de execução, varrendo as árvores visual e lógica e trocando os pincéis por uma tabela claro↔escuro, de forma preguiçosa por página.
- **Nada trava a janela:** todo trabalho pesado roda em *runspaces* em segundo plano (STA quando precisa de COM/Shell), com fila e `DispatcherTimer` para devolver o resultado à interface.
- **APIs do Windows:** WMI/CIM (hardware, sensores, contadores de desempenho), **Windows Update Agent COM API** (busca e instalação de drivers), `DwmSetWindowAttribute` (barra de título escura), `SHEmptyRecycleBin`, `Checkpoint-Computer` (pontos de restauração) e as WMI da Acer, Lenovo e ASUS (ventoinhas), com a política de refrigeração do Windows como alternativa em qualquer PC.
- **Hardware heterogêneo:** um perfil do computador (`Get-PerfilComputador`) decide a classe do PC e quais opções aparecem. Recursos de um fabricante só aparecem quando o hardware responde.
- **Resultado conferido:** a limpeza mede o espaço realmente ocupado no disco antes e depois, e cada comando de ventoinha, energia ou programa fechado é lido de volta. Se não funcionou, o Orbis diz.
- **Segurança por padrão:** backups antes de cada mudança, restauração completa, bloqueio de drivers de hardware defeituoso, exclusão de pastas de nuvem e uma explicação calma antes das ações importantes (que o usuário pode dispensar) e animações na taxa de atualização da tela (60, 120, 144 Hz…).

## Estrutura

```
Orbis/
├── OTIMIZADOR.bat         # abre o app (compila o Orbis.exe na 1ª vez)
├── app/
│   ├── lancador.cs        # lançador sem janela de console (C#)
│   ├── compilar.ps1       # compila o lançador com o csc.exe do Windows
│   ├── preparar-logo.ps1  # gera logos claro/escuro e o ícone
│   └── assinaturas.json   # SHA-256 dos scripts (verificação de integridade)
├── scripts/
│   ├── hub.ps1            # a janela inteira (XAML + lógica da interface)
│   ├── comum.ps1          # base: energia, Acer WMI, utilidades; carrega os demais
│   ├── computador.ps1     # análise do hardware e classe do PC
│   ├── trabalho.ps1       # limpeza, atualizações, drivers, duplicados
│   ├── jogos.ps1          # reconhecimento de jogos e dicas por motor
│   ├── recursos.ps1       # Raio-X, Placar, Teste de calor, integridade
│   ├── impacto.ps1        # funções de impacto alto, internet, tempo de ligar, modo trabalho
│   ├── gpu.ps1            # preferência de GPU por aplicativo
│   └── restaurar.ps1      # desfaz tudo a partir dos backups
├── testes/
│   ├── simular-pcs.ps1    # 17 computadores simulados: ASUS, Lenovo, Acer, Dell, HP, PCs montados…
│   └── limpeza.ps1        # confere se a limpeza e o fechamento de programas dizem a verdade
├── docs/prints/           # capturas de tela
├── TERMOS-DE-USO.txt
└── COMO-USAR.txt
```

Arquivos gerados no uso (backups, relatórios e configurações) ficam em `backup/` e `relatorios/` e não vão para o repositório.

## Privacidade e segurança

- Sem login, conta ou telemetria. O Orbis não faz requisições de rede próprias. As únicas conexões são as do próprio Windows, quando você pede (Windows Update e teste de ping).
- Lê apenas informações técnicas do computador. Não lê documentos, senhas, cookies, histórico ou conversas.
- Algumas otimizações de jogos adicionam **apenas a pasta do jogo** às exclusões do Windows Defender. Cada pasta é registrada e removida pelo **Restaurar tudo**.
- Quem alterar o código pode gerar novas assinaturas com `. .\scripts\comum.ps1; New-Assinaturas`.

## Aviso

O Orbis é fornecido "como está", sem garantia. Leia os [Termos de Uso](TERMOS-DE-USO.txt).
Acer, Nitro, Windows, Intel, NVIDIA, Riot Games, VALORANT, Epic Games, Fortnite e demais marcas pertencem aos seus donos. Este projeto não tem ligação com nenhuma delas.

---

<p align="center">Feito por <a href="https://github.com/Regauer">Regauer</a></p>

## Licença

**Copyright © 2026 Regauer.** Criado e mantido por [Regauer](https://github.com/Regauer).

[GPL-3.0](LICENSE): pode estudar, usar e modificar, desde que versões distribuídas continuem abertas sob a mesma licença e mantenham o crédito ao autor (exigido também pelos Termos, conforme a seção 7(b) da GPL-3.0). Veja também os [Termos de Uso](TERMOS-DE-USO.txt).
