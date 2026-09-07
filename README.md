# Depósito Lotado

Sokoban clássico: empurre as caixas até os alvos, sem travar nenhuma contra parede ou contra
outra caixa. Setas do teclado no desktop, botões na tela no celular. Joga direto no navegador,
sem instalar nada.

**Jogo e interface 100% escritos em Lua.** O único JavaScript no projeto inteiro é
[fengari-web](https://github.com/fengari-lua/fengari-web) vendorizado (`vendor/fengari-web.js`)
— uma VM de Lua 5.3 compilada pra JavaScript. Isso é inevitável (navegador só executa JS e
WASM nativamente, do mesmo jeito que rodar Java no navegador precisaria de uma JVM-em-JS), mas
nenhuma linha de lógica de jogo, renderização ou input é JavaScript: tudo em `logica/sokoban.lua`
e `web/ui.lua` é Lua de verdade, rodando através dessa VM.

## Índice

- [Como jogar](#como-jogar)
- [Como rodar localmente](#como-rodar-localmente)
- [Como funciona](#como-funciona)
- [A ponte Lua → navegador](#a-ponte-lua--navegador)
- [Testes](#testes)
- [Estrutura de arquivos](#estrutura-de-arquivos)
- [Deploy](#deploy)
- [O que é MVP de propósito](#o-que-é-mvp-de-propósito)

## Como jogar

- Setas do teclado ou os botões na tela pra mover.
- `Z` ou `U` desfaz o último movimento.
- `R` reinicia o nível atual.
- 4 níveis, dificuldade crescente. Termina o nível quando toda caixa está em cima de um alvo.

## Como rodar localmente

Não precisa de Node, não precisa de build: é HTML/CSS/Lua estático.

```bash
python3 -m http.server 8080
```

Abre `http://localhost:8080`.

Pra rodar os testes da lógica (isso sim precisa de um interpretador Lua instalado):

```bash
lua logica/testes.lua
```

## Como funciona

Notação clássica de Sokoban pra definir nível: `#` parede, `.` alvo, `$` caixa, `*` caixa já no
alvo, `@` jogador, `+` jogador em cima de um alvo, espaço = chão vazio. `Sokoban.carregarNivel`
faz o parsing disso pra um estado (posições de parede/alvo/caixa/jogador). `Sokoban.mover` aplica
uma direção: anda pro chão livre, empurra caixa se tiver uma no caminho (e o espaço atrás dela
estiver livre), ou não faz nada se o movimento for inválido — mesmo padrão de "decisão ignorada"
dos outros jogos do portfólio. Vence quando toda posição de alvo tem uma caixa em cima.

Os 4 níveis fixos do jogo foram verificados como solucionáveis por um solver BFS escrito à parte
(não faz parte do jogo, só uma ferramenta de desenvolvimento) que também extraiu a sequência de
movimentos mais curta de cada um — essas sequências viraram os testes de integração da suíte.

## A ponte Lua → navegador

`logica/sokoban.lua` é Lua puro, sem nenhuma dependência: roda igual num interpretador `lua` de
linha de comando e dentro do fengari no navegador. `web/ui.lua` usa a biblioteca `js` do
fengari-web pra manipular o DOM a partir do Lua (`document:getElementById`, criar elemento,
escutar evento).

**Gotcha real descoberto testando** (documentado também no topo de `web/ui.lua`): quando você
registra um callback com `elemento:addEventListener("evento", minhaFuncao)` — sintaxe de dois
pontos — o fengari-web chama a função Lua como `minhaFuncao(self, evento)`. O primeiro parâmetro
é o `this` do JavaScript (o próprio elemento ou `window`), o evento de verdade vem no **segundo**
parâmetro. Esquecer isso faz todo `evento.key` vir `nil` silenciosamente, sem erro nenhum — só
descobri arrastando um teste real com Playwright e imprimindo o evento inteiro no console.

Um segundo detalhe da mesma família: chamar um método nativo do DOM com ponto em vez de dois
pontos (`elemento.removeAttribute("hidden")` em vez de `elemento:removeAttribute("hidden")`)
quebra com `TypeError: Illegal invocation`, porque o `this` não fica amarrado à chamada. Esse foi
um bug real que o teste automatizado pegou antes do lançamento (ver seção de testes).

## Testes

```bash
lua logica/testes.lua
```

22 testes, sem framework nenhum (sem busted, sem luaunit): um runner de verificação simples, no
mesmo espírito dos outros projetos do portfólio em linguagem sem framework de teste embutido
(Java, Go). Cobre: mover pra chão livre, andar contra parede é ignorado, empurrar caixa livre,
empurrar caixa contra parede é bloqueado, empurrar caixa contra outra caixa é bloqueado, vitória
só quando todos os alvos têm caixa, mover depois de vencido é ignorado, desfazer restaura
jogador/caixas/contagem, desfazer sem histórico não quebra, contagem de movimentos só sobe em
movimento válido, e os 4 níveis reais do jogo resolvidos de ponta a ponta pela sequência do
solver BFS.

Testado manualmente também com Playwright headless (Chromium): nível 1 resolvido via teclado,
nível 2 resolvido via botões de toque (a mesma sequência do solver, simulando clique — não
arrasto, já que Sokoban é baseado em passo discreto, não arrasto), desfazer, reiniciar com `R`,
e confirmação de que a tela de vitória aparece e desaparece corretamente. Foi esse teste que
pegou o bug do `removeAttribute` com ponto descrito acima — sem ele, o nível 1 registrava o
movimento (HUD contava certo) mas a tela de vitória nunca aparecia, silenciosamente.

## Estrutura de arquivos

```
index.html                 shell da página, carrega fengari-web + os dois arquivos .lua
styles.css                  visual (tema de depósito/armazém), animação mínima
logica/
  sokoban.lua                lógica pura: carregarNivel, mover, desfazer, venceu, NIVEIS
  testes.lua                  suíte de testes (roda com `lua logica/testes.lua`)
web/
  ui.lua                       DOM, teclado, botões de toque — chama Sokoban.*
vendor/
  fengari-web.js                VM de Lua compilada pra JS (única dependência do projeto)
```

## Deploy

Site estático puro, sem build nenhum: sobe `index.html`, `styles.css`, `logica/`, `web/` e
`vendor/` direto em qualquer hospedagem estática.

## O que é MVP de propósito

- **4 níveis fixos**: escopo fechado de propósito, mesmo padrão dos outros jogos do portfólio.
- **Sem geração procedural de nível**: cada nível é hand-crafted e verificado por solver, não
  gerado automaticamente.
- **Sem som**: fora do escopo, mesmo motivo dos jogos anteriores.
