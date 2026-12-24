# App Carro: brainstorm (24-12-2026)

Projeto à parte do site «um pedaço de vida». Ainda não há código; estamos a decidir o que a app faz.

## O que já ficou dito

- É uma app para iPhone. O GitHub compila-a num Mac na nuvem e entrega o ficheiro `.ipa`, que se instala com AltStore ou Sideloadly e a conta Apple do Tomás. Com uma conta gratuita, a app tem de ser renovada de 7 em 7 dias.
- Lê o carro por um **adaptador OBD-II Wi-Fi**, que o Tomás já tem. A app liga-se à rede Wi-Fi do adaptador.
  - Lê as rotações, a posição do acelerador e a velocidade.
  - Lê a pressão do turbo só se o carro a disponibilizar pelo OBD.
- Faz, em tempo real, o **som do motor de outro carro**, a acompanhar as rotações e o acelerador.
  - Há vários carros à escolha, todos com nomes genéricos, sem marcas:
    - um V12 italiano, agudo;
    - um V8 americano grave, com o assobio do supercharger;
    - um 4 cilindros turbo, com o sopro do turbo e o estalo ao levantar o pé.
  - Pode-se subir o volume do motor e do turbo, cada um à parte.
- O som sai pelas **colunas do carro**.
  - O motor ouve-se à frente e o turbo de um dos lados, junto a uma porta, para ser mais realista.
  - Cada som tem o seu lugar (efeito 3D). Nas colunas do carro, por Bluetooth, isto fica sobretudo entre a esquerda e a direita.

- **O CarPlay é com fio.** Por isso, o iPhone pode estar ligado ao Wi-Fi do adaptador OBD sem perder o CarPlay.
- **Também toca parado:** ao acelerar em ponto morto, o som segue as rotações.
- **Abre-se à mão, por agora.** Se o Tomás abrir outra app (GPS, música), o som continua em segundo plano: o iOS permite isto a apps que estão a tocar áudio.
- **Com música, mistura-se:** o motor toca por cima da música sem a baixar.
- **O carro é uma opção na app:** o Tomás tem um Renault Clio de 2021 (ano a confirmar). A app pergunta ao carro, pelo OBD, que dados ele dá (rotações, acelerador, pressão no coletor) e adapta-se. Assim funciona também noutros carros.
- **Clio a gasolina, com turbo e GPL.** O OBD dá as rotações e o acelerador nas duas versões, gasolina e GPL. A pressão no coletor deve dar para estimar o turbo; confirma-se no carro.

## Motor em 3D (pedido a 24-12)

Quando se escolhe um motor, aparece esse motor em 3D, a trabalhar ao ritmo do carro:
- os pistões e a cambota (ou os rotores) acompanham as rotações;
- o turbo ou o compressor gira mais depressa com a pressão; ao levantar o pé, a válvula alivia;
- o escape solta estalos e chamas ao levantar o pé, ao mesmo tempo que o som.

Proposta:
- O motor 3D é montado pela app a partir dos mesmos números do som: o número de cilindros, a disposição (em linha, em V, boxer ou rotativo) e o turbo ou compressor. Assim não é preciso desenhar doze modelos à mão.
- O Tomás quer a animação também com o carro a andar, porque vai como passageiro. Há um botão «Vou como passageiro»: com ele ligado, a animação completa aparece sempre. Com ele desligado e o carro a andar (o OBD dá a velocidade), o ecrã fica simples, para quem conduz.
- Som: sintetizado para começar (proposta minha, porque os mesmos números fazem o som e o 3D); gravações reais mais tarde, para os favoritos.

**Decisão a 24-12:** fez-se um vídeo de teste no Flow (um V8 com compressor, em corte, que gastou 24 créditos). Ficou realista, mas a câmara aproxima-se. O Tomás preferiu não gastar cerca de 600 créditos nos 12 motores. A v1 fica com o conta-rotações desenhado na app; a app já sabe tocar vídeos `motor-<id>.mp4` em loop, se um dia se juntarem.

## Catálogo de motores (proposta; nomes genéricos, sem marcas)

Cada motor tem o número de cilindros, a forma de encher (atmosférico, turbo ou compressor), o ralenti e o corte, o sítio de onde vem o som e o seu carácter.

| # | Nome na app | Motor | Ralenti / corte | De onde vem o som | Carácter |
|---|---|---|---|---|---|
| 1 | Americano clássico | V8 de 6,4 L dos anos 60, atmosférico, com carburador | 600 / 5000 rpm | Frente; escape atrás | Grave, borbulhante, de baixa rotação; o ralenti abana |
| 2 | Americano com compressor | V8 com compressor de lóbulos | 750 / 6500 rpm | Frente; o compressor no meio, por cima | O assobio do compressor sobe com as rotações |
| 3 | Americano moderno | V8 de cambota plana, atmosférico | 800 / 8200 rpm | Frente | Mais agudo e rápido, a rasgar |
| 4 | Italiano | V12 atmosférico | 1000 / 9000 rpm | Centro / trás | Agudo, a cantar nas altas |
| 5 | Japonês | 6 cilindros em linha, biturbo, dos anos 90 | 800 / 7000 rpm | Frente; turbos do lado direito | Muito suave; assobio e sopro ao levantar o pé |
| 6 | Japonês de alta rotação | 4 cilindros atmosférico; o som muda de tom às 6000 rpm | 900 / 9000 rpm | Frente | Arranha nas altas, como uma moto |
| 7 | Japonês rotativo | Motor rotativo de dois rotores | 1000 / 9000 rpm | Frente | Zumbido metálico; ralenti aos soluços |
| 8 | Alemão boxer | 6 cilindros boxer atmosférico, motor atrás | 900 / 9000 rpm | Atrás | Uivo seco e mecânico, a vir de trás |
| 9 | Alemão de 5 cilindros | 5 cilindros em linha, turbo | 850 / 7000 rpm | Frente; turbo do lado esquerdo | Rouco e irregular (som de rali); estalos no escape |
| 10 | Alemão biturbo | V8 biturbo com os turbos dentro do V | 700 / 7200 rpm | Frente | Força grave, com o sopro dos dois turbos |
| 11 | Inglês | V12 de grande turismo, atmosférico | 650 / 6800 rpm | Frente | Suave e encorpado, elegante |
| 12 | Ciclo Otto puro | 4 cilindros atmosférico simples, sem turbo nem compressor | 800 / 6500 rpm | Frente | O som limpo de referência, para comparar com os outros |

**Nota:** quase todos os motores a gasolina usam o ciclo Otto. O n.º 12 é o motor mais simples, sem nada a ajudar, e serve de comparação.
**Turbo e compressor:** volume à parte; podem vir de um lado, junto a uma porta, como se pediu.

## Perguntas em aberto

- Confirmar o motor no livrete. Gasolina turbo com GPL num Clio de 2021 deve ser o 1.0 TCe 100 GPL, de 3 cilindros.
- Os sons são sintetizados pela app ou vêm de gravações com licença livre?

## Regras

- Nada de mexer no ecrã a conduzir: depois de ligada, a app funciona sozinha.
- Sem marcas nem logótipos de fabricantes nos nomes nem nos sons.
