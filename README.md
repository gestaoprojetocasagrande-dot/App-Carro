# App Carro

App para iPhone que lê o carro por um adaptador **OBD-II Wi-Fi** (ELM327) e faz, em tempo real, o som de outro motor pelas colunas do carro. Segue as rotações, o acelerador e o turbo; mostra as rotações, a velocidade, a mudança estimada e a pressão do turbo.

Há 12 motores à escolha (V8 clássico, V12, rotativo, boxer, 5 cilindros…), todos sintetizados pela app, e um **modo demonstração** para experimentar em casa sem carro.

> **Segurança:** não há nada para mexer a conduzir. Abre-se a app, carrega-se em **Ligar som** antes de arrancar, e depois funciona sozinha.

---

## 1. Publicar o projeto no GitHub (GitHub Desktop)

1. Abra o **GitHub Desktop** e entre na sua conta.
2. **File → Add Local Repository…** e escolha a pasta `app-carro`.
3. Carregue em **Publish repository**.
   - Se deixar **Keep this code private** marcado, o repositório fica privado. Atenção: num repositório privado, cada minuto de Mac do GitHub Actions conta como 10 no plano gratuito; num repositório **público** são ilimitados.
4. Sempre que fizer alterações: **Commit to main** e depois **Push origin**.

## 2. Descarregar o `.ipa`

Cada *push* põe o GitHub a compilar a app num Mac na nuvem (demora uns 5 a 10 minutos).

1. No site do repositório, abra o separador **Actions**.
2. Escolha a execução mais recente de **Compilar IPA** (com o visto verde).
3. Em baixo, em **Artifacts**, descarregue **AppCarro-ipa**.
4. Descompacte o `.zip`: lá dentro está o `AppCarro.ipa`.

Para compilar sem fazer alterações: **Actions → Compilar IPA → Run workflow**.

## 3. Instalar no iPhone (conta Apple gratuita)

### Com o Sideloadly (Windows ou Mac)

1. Instale o **Sideloadly** e o iTunes (no Windows, a versão do site da Apple).
2. Ligue o iPhone ao computador por cabo e desbloqueie-o.
3. Arraste o `AppCarro.ipa` para o Sideloadly, escreva o seu Apple ID e carregue em **Start**.
4. No iPhone: **Definições → Geral → VPN e gestão de dispositivos**, toque no seu Apple ID e em **Confiar**.

### Com o AltStore (alternativa)

1. Instale o **AltServer** no computador e, a partir dele, o **AltStore** no iPhone.
2. Passe o `AppCarro.ipa` para o iPhone (AirDrop, Ficheiros) e abra-o com o AltStore (**My Apps → +**).

### O painel em direto e a conta gratuita

A app traz uma extensão, o **painel em direto** (secção 5). Com a conta Apple gratuita, a extensão conta como **mais um App ID**: a App Carro gasta 2 dos 10 App IDs que a Apple deixa registar por semana.

Se o Sideloadly se queixar (por exemplo, do limite de App IDs), abra **Advanced Options**, marque **Remove app extensions** e carregue outra vez em **Start**. O AltStore faz a mesma pergunta e também deixa remover as extensões. A app continua a funcionar como antes, só sem o painel em direto.

### Renovar de 7 em 7 dias

Com uma conta Apple gratuita, a app deixa de abrir ao fim de **7 dias**.
- **Sideloadly:** volte a instalar o mesmo `.ipa`; as definições e as mudanças aprendidas ficam.
- **AltStore:** **My Apps → Refresh All**, com o AltServer ligado na mesma rede.

### Modo de programador

Desde o iOS 16, as apps instaladas assim só abrem com o Modo de programador ligado:
**Definições → Privacidade e segurança → Modo de programador → ligar**. O iPhone reinicia e pede para confirmar. (A opção só aparece depois de instalar a primeira app por cabo.)

## 4. No carro

1. Ligue o adaptador OBD-II à ficha do carro (por baixo do volante) e ponha o carro a trabalhar.
2. No iPhone: **Definições → Wi-Fi** e escolha a rede do adaptador (por exemplo, `WiFi_OBDII`). O iPhone avisa que a rede **não tem Internet**: é normal, deixe-a ligada. O CarPlay por fio continua a funcionar.
3. Abra a App Carro. Na primeira vez, o iOS pergunta se a app pode **encontrar dispositivos na rede local**: carregue em **Permitir**.
   - Se recusou: **Definições → Privacidade e segurança → Rede local → App Carro**.
4. A bolinha no topo fica **verde** («Ligado ao carro»). Carregue em **Ligar som**.
5. Pode abrir o GPS ou a música: o som do motor continua em segundo plano e mistura-se com a música, sem a baixar.

Se a ligação cair, a app tenta outra vez sozinha de 3 em 3 segundos. O endereço do adaptador muda-se em **Definições** (normalmente `192.168.0.10`, porta `35000`).

**Turbo:** se o carro der a pressão no coletor (PID 0B), a app mostra a pressão real (coletor − pressão atmosférica). Se não der, mostra «–» e o turbo do som segue o acelerador e as rotações.

**Mudança:** a app aprende as relações da caixa enquanto conduz (velocidade a dividir pelas rotações) e guarda-as no perfil do carro. Depois de passar por todas as mudanças durante uns segundos cada, a numeração fica certa. Com o carro parado ou a embraiagem a patinar, mostra «–». Se aprender mal: **Definições → Esquecer as mudanças aprendidas**.

**Estalos no escape:** no ecrã principal, o interruptor **Estalos no escape** liga ou desliga os estalos ao levantar o pé, e a barra por baixo escolhe a intensidade (de 0 a 100 %). O interruptor **Turbo / compressor** cala o turbo ou o compressor sem perder o volume escolhido. Tudo fica guardado.

**Com o som desligado**, o iOS pode suspender a app em segundo plano; ao voltar a abri-la, liga-se outra vez ao adaptador.

## 5. Painel em direto

Enquanto o som está ligado, a app mostra um painel escuro com o motor escolhido, as rotações e a mudança. Aparece sozinho ao carregar em **Ligar som** e desaparece ao desligar o som.

- **Ecrã bloqueado:** o painel completo, com os botões.
- **Dynamic Island** (nos iPhones que a têm): o motor, a mudança e as rotações; toque sem largar para abrir o painel com os botões.
- **CarPlay** (iOS 26 ou mais recente): aparece no ecrã inicial do CarPlay, em versão compacta e sem botões: o motor e a mudança à esquerda, as rotações à direita.

Os botões (laranja = ligado, cinzento = desligado):
- **Som:** desliga o som e fecha o painel;
- **Estalos:** liga ou desliga os estalos no escape;
- **Turbo** ou **Compressor:** liga ou desliga o som do turbo ou do compressor (só nos motores que o têm);
- **Motor:** passa ao motor seguinte da lista.

Os botões são para quem vai como passageiro ou para o carro parado: quem conduz não mexe no painel.

Se o painel não aparecer: **Definições → App Carro → Atividades em direto → ligar**.

## 6. Modo demonstração (em casa, sem carro)

1. Ligue **Modo demonstração (sem carro)** no fim do ecrã principal.
2. Carregue em **Ligar som**.
3. Mexa nos sliders de **Rotações** e **Acelerador** e escolha motores diferentes.
4. Para ouvir o sopro do turbo (blow-off) e os estalos do escape (com **Estalos no escape** ligado): acelerador a fundo acima das 3000 rpm e largar de repente.

## 7. Vídeos do motor (para a v2)

O quadro do motor no ecrã principal já está preparado para vídeos feitos no Google Flow. Ponha os ficheiros na pasta `AppCarro/` e faça *push*:

- `motor-<id>.mp4`: o motor a trabalhar, em loop. A app acelera o vídeo com as rotações (1× = 2000 rpm, de 0,25× a 3×).
- `chamas-<id>.mp4`: as chamas do escape, com fundo preto; aparecem por cima ao levantar o pé com rotações altas.

Sem vídeo, aparece um conta-rotações desenhado.

| id | Motor |
|---|---|
| `v8-classico` | Americano clássico |
| `v8-compressor` | Americano com compressor |
| `v8-plano` | Americano moderno |
| `v12-italiano` | Italiano |
| `i6-biturbo` | Japonês |
| `i4-alta` | Japonês de alta rotação |
| `rotativo` | Japonês rotativo |
| `boxer6` | Alemão boxer |
| `i5-turbo` | Alemão de 5 cilindros |
| `v8-biturbo` | Alemão biturbo |
| `v12-ingles` | Inglês |
| `i4-otto` | Ciclo Otto puro |

## 8. Como está feito

- `CarroCore/`: lógica pura em Swift, com testes (`swift test --package-path CarroCore`, num Mac):
  - `ELM327.swift`: respostas do adaptador e fórmulas dos PIDs;
  - `Driving.swift`: estimador da mudança e calibração do acelerador;
  - `EngineCatalog.swift`: os 12 motores;
  - `EngineSynth.swift`: o gerador do som (explosões, harmónicos, ruído de admissão e escape, turbo, compressor, blow-off, estalos).
- `AppCarro/`: a app em SwiftUI (`OBDClient` com Network.framework, `SoundEngine` com AVAudioEngine, `LiveActivityController` com ActivityKit).
- `AppCarroWidgets/`: a extensão do painel em direto (WidgetKit), que vai dentro da app, em `AppCarro.app/PlugIns`.
- `Shared/`: o que a app e a extensão partilham: os dados do painel e os botões (`LiveActivityIntent`, que correm no processo da app).
- `project.yml`: o projeto Xcode é gerado pelo XcodeGen.
- `.github/workflows/ipa.yml`: corre os testes, compila sem assinatura e monta o `AppCarro.ipa`.
- `tools/make_icon.py`: gera o ícone (`python3 tools/make_icon.py`, precisa do Pillow).
