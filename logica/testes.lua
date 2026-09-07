-- Runner de testes sem dependência nenhuma (sem busted, sem luaunit): roda
-- com `lua logica/testes.lua`. Ver README, seção "Testes".

dofile("logica/sokoban.lua")

local total, falhas = 0, 0

local function verificar(descricao, condicao)
  total = total + 1
  if condicao then
    print("OK   - " .. descricao)
  else
    falhas = falhas + 1
    print("FAIL - " .. descricao)
  end
end

local function nivelTeste(texto)
  return Sokoban.carregarNivel(texto)
end

-- Nível mínimo pra testar cada regra isoladamente, sem depender dos níveis
-- reais do jogo.
local NIVEL_SIMPLES = [[
#####
#@$.#
#####]]

local NIVEL_PAREDE_ATRAS_DA_CAIXA = [[
#####
#@$##
#####]]

local NIVEL_DUAS_CAIXAS_GRUDADAS = [[
######
#@$$.#
######]]

-- 1. Mover pra chão vazio.
do
  local nivel = [[
#####
#@ .#
#####]]
  local estado = nivelTeste(nivel)
  local depois = Sokoban.mover(estado, "direita")
  verificar("mover pra chão vazio anda o jogador", depois.jogador.x == 3 and depois.jogador.y == 2)
  verificar("mover não altera o estado original (imutável)", estado.jogador.x == 2)
end

-- 2. Andar contra parede é ignorado.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  local depois = Sokoban.mover(estado, "cima")
  verificar("andar contra parede não move o jogador", depois.jogador.x == estado.jogador.x and depois.jogador.y == estado.jogador.y)
  verificar("andar contra parede devolve o mesmo estado (mesma referência)", depois == estado)
end

-- 3. Empurrar caixa pra chão livre.
do
  local estado = nivelTeste([[
######
#@$  #
######]])
  local depois = Sokoban.mover(estado, "direita")
  verificar("empurrar caixa move a caixa junto", depois.caixas["4,2"] == true and depois.caixas["3,2"] == nil)
  verificar("empurrar caixa move o jogador pro lugar dela", depois.jogador.x == 3)
end

-- 4. Empurrar caixa contra parede é bloqueado.
do
  local estado = nivelTeste(NIVEL_PAREDE_ATRAS_DA_CAIXA)
  local depois = Sokoban.mover(estado, "direita")
  verificar("empurrar caixa contra parede não move nada", depois == estado)
end

-- 5. Empurrar caixa contra outra caixa é bloqueado.
do
  local estado = nivelTeste(NIVEL_DUAS_CAIXAS_GRUDADAS)
  local depois = Sokoban.mover(estado, "direita")
  verificar("empurrar caixa contra outra caixa não move nada", depois == estado)
end

-- 6. Caixa no alvo conta como vitória só quando TODOS os alvos têm caixa.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  verificar("nível recém-carregado não está vencido", not Sokoban.venceu(estado))
  local depois = Sokoban.mover(estado, "direita")
  verificar("empurrar a última caixa pro alvo vence o nível", Sokoban.venceu(depois))
end

-- 7. Depois de vencido, mover não faz mais nada.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  local vencido = Sokoban.mover(estado, "direita")
  local depoisDeVencido = Sokoban.mover(vencido, "esquerda")
  verificar("mover depois de vencido é ignorado", depoisDeVencido == vencido)
end

-- 8. Desfazer volta pro estado anterior.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  local depois = Sokoban.mover(estado, "direita")
  local desfeito = Sokoban.desfazer(depois)
  verificar("desfazer restaura a posição do jogador", desfeito.jogador.x == estado.jogador.x)
  verificar("desfazer restaura a posição das caixas", desfeito.caixas["3,2"] == true)
  verificar("desfazer tira o estado de vencido", not Sokoban.venceu(desfeito))
  verificar("desfazer restaura a contagem de movimentos", desfeito.movimentos == 0)
end

-- 9. Desfazer sem histórico (início do nível) não quebra.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  local depois = Sokoban.desfazer(estado)
  verificar("desfazer no início do nível devolve o mesmo estado", depois == estado)
end

-- 10. Contagem de movimentos só sobe em movimento válido.
do
  local estado = nivelTeste(NIVEL_SIMPLES)
  local bloqueado = Sokoban.mover(estado, "cima") -- parede
  verificar("movimento bloqueado não incrementa contador", bloqueado.movimentos == 0)
  local valido = Sokoban.mover(estado, "direita")
  verificar("movimento válido incrementa contador", valido.movimentos == 1)
end

-- 11. Todos os 4 níveis fixos do jogo são resolvidos pela sequência
-- encontrada por um solver BFS à parte (roda de ponta a ponta usando a
-- própria Sokoban.mover, não uma cópia da lógica).
local SOLUCOES = {
  { "cima", "direita", "cima", "direita", "baixo", "direita", "cima", "direita", "baixo" }, -- Duas caixas
  { "baixo", "direita", "esquerda", "cima", "cima", "direita", "direita", "cima", "direita", "baixo", "baixo", "baixo", "direita", "baixo", "esquerda", "esquerda", "cima" }, -- O desvio
  { "direita", "cima", "esquerda", "esquerda", "cima", "esquerda", "baixo", "baixo" }, -- Aperta o passo
}

verificar("nível 1 (Primeiro empurrão) é resolvido em 1 movimento", (function()
  local estado = Sokoban.carregarNivel(Sokoban.NIVEIS[1].texto)
  estado = Sokoban.mover(estado, "direita")
  return Sokoban.venceu(estado)
end)())

for i, solucao in ipairs(SOLUCOES) do
  local nivel = Sokoban.NIVEIS[i + 1]
  local estado = Sokoban.carregarNivel(nivel.texto)
  for _, direcao in ipairs(solucao) do
    estado = Sokoban.mover(estado, direcao)
  end
  verificar("nível " .. (i + 1) .. " (" .. nivel.nome .. ") é resolvido pela sequência do solver BFS", Sokoban.venceu(estado))
end

print()
print(total .. " teste(s), " .. falhas .. " falha(s)")
if falhas > 0 then
  os.exit(1)
end
