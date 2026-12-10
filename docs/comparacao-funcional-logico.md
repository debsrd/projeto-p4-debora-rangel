# ETAPA 08 — Comparação entre Funcional e Lógico

**Tag:** `[P4-ETAPA-08]`
**Base da análise:** `funcional/Biblioteca.hs`, `funcional/Main.hs` (Haskell) comparados a `logico/biblioteca.pl` (Prolog). As duas implementações resolvem o mesmo problema da Etapa 1, usam as mesmas regras, as mesmas mensagens de erro e os mesmos 15 casos de teste da Etapa 2 (`runghc Main.hs --validar` e `validar/0`).

## Resumo da diferença de pensamento

- **Funcional:** *"Que transformação devo aplicar aos dados?"* O programa é um conjunto de funções que recebem uma biblioteca e devolvem outra.
- **Lógico:** *"Que relações precisam ser verdadeiras para que esta consulta seja satisfeita?"* O programa é uma base de fatos e regras, e o interpretador prova (ou não) o que se pergunta.

A mesma regra do problema, o limite de 3 livros, escrita nos dois estilos:

```haskell
-- Haskell: uma FUNCAO que olha a biblioteca e devolve Nothing ou (Just erro)
regraLimite limite b u _ =
  violaSe (length (emprestimosDe (usCodigo u) b) >= limite) LimiteAtingido
```

```prolog
% Prolog: uma RELACAO que diz quando o motivo limite_atingido e verdadeiro
violacao(Usuario, Livro, limite_atingido) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    total_emprestimos(Usuario, N),
    limite_emprestimos(Max),
    N >= Max.
```

## 1. Representação

**Funcional.** Os dados são **tipos** declarados com `data`: `Livro`, `Usuario`, `Emprestimo` e `Biblioteca`. O estado inteiro do sistema é **um valor** (`Biblioteca`, com dois `Map` e uma lista). Os erros são um tipo soma (`Erro`) e as regras são funções do tipo `Regra = Biblioteca -> Usuario -> Livro -> Maybe Erro`. O número de cópias é **guardado** em `lvCopias` e uma transformação o altera, produzindo um novo `Livro`.

**Lógico.** Os dados são **fatos**: `livro(1, 'Dom Casmurro', 2)`, `usuario(10, 'Ana')`, `emprestimo(10, 1)`. O estado é o conjunto de fatos da base de conhecimento. O número de cópias disponíveis **não é guardado**: `disponiveis/2` o **deriva** (cópias totais menos empréstimos ativos). Os erros são átomos (`limite_atingido`) dentro de termos (`erro(Motivo)`).

| Aspecto | Haskell | Prolog |
|---|---|---|
| Unidade de dados | Tipo com campos nomeados | Fato (termo) com campos posicionais |
| Tipagem | Estática: `cadastrarLivro 1 2 3` nem compila | Sem tipos: erros de tipo só aparecem na execução (por isso `cadastrar_livro/4` testa `integer(Copias)`) |
| Informação derivada | Guardada e atualizada (`lvCopias`) | Calculada sob demanda (`disponiveis/2`) |
| Regras do problema | Valores (funções) em uma lista | Cláusulas de uma relação |
| Erros | Tipo `Erro`, dentro de `Either` | Termo `erro(Motivo)` unificado em um argumento |

## 2. Controle

**Funcional: o programador define o processo.** Em `emprestarCom`, a ordem é escrita: procurar o livro, procurar o usuário, verificar as regras na ordem da lista `regrasPadrao` e só então construir a nova biblioteca. O bloco `do` do `Either` interrompe no primeiro `Left`. O programador também controla a composição das operações (`emprestar 10 1 b >>= devolver 10 1`) e quem muda de estado (só `laco`, no `Main.hs`, repassa a biblioteca adiante).

**Lógico: o programador define relações, e o interpretador controla a busca.** Em Prolog não há instrução de "o que fazer depois". O programador escreve fatos, `violacao/3` e `pode_emprestar/2`; quem decide como provar é o motor de inferência, que tenta as cláusulas de cima para baixo e da esquerda para a direita, com backtracking. A ordem das cláusulas de `violacao/3` ainda importa (define qual é a "primeira" violação), mas ela é a ordem de **tentativa**, não uma sequência de comandos.

Duas consequências concretas no projeto:

1. **Direção.** Uma função em Haskell tem direção (entra o código do livro, sai o resultado). Uma relação em Prolog não: `livro(1, T, C)` descobre título e cópias, e `livro(Cod, 'Iracema', _)` descobre o código. A pergunta "quem tem este livro?" ficou em `quem_tem(Livro, Nome)`, que é só `emprestimo/2` combinado com `usuario/2`; em Haskell seria uma função nova.
2. **Efeito.** Em Haskell, nenhuma operação altera nada: devolve uma nova biblioteca (se dá erro, a antiga continua intacta). Em Prolog, `emprestar/3` e `devolver/3` **alteram a base** com `assertz` e `retract`, que é o único ponto impuro da solução.

## 3. Busca

**Funcional.** A busca é **explícita**, feita por funções que o programador escolhe: `Map.lookup` para livro e usuário por código, `filter` e `any` para os empréstimos (`emprestimosDe`, `ehEmprestimo`), `mapMaybe` para montar a lista de títulos. Cada função devolve **um resultado** (`Maybe`, `Either` ou lista já pronta). A estrutura de dados importa: `Map` busca em tempo logarítmico, a lista de empréstimos percorre tudo.

**Lógico.** A busca é **o próprio mecanismo da linguagem**: unificação dos fatos mais backtracking. Em `pode_pegar(Usuario, Livro)`, o interpretador percorre os livros, e para cada um tenta provar que não há violação; `findall(L, pode_pegar(10, L), Ls)` devolve `[2, 3, 4, 5]` sem nenhum laço escrito. O programador não escolhe como percorrer; o interpretador decide a indexação.

Observação honesta: a pergunta da Etapa 1, *"quais livros o usuário X pode pegar emprestado agora?"*, só foi implementada em Prolog (`pode_pegar/2`). Em Haskell ela não existe em `Biblioteca.hs`; seria uma compreensão de lista sobre `Map.elems (livros b)` filtrando os livros em que nenhuma regra é violada, ou seja, uma função nova a escrever, enquanto em Prolog ela saiu em poucas linhas (`pode_pegar/2`), reaproveitando `violacao/3`.

## 4. Recursão

**Funcional.** O núcleo (`Biblioteca.hs`) **não tem recursão explícita**: a repetição é feita por funções de alta ordem (`map`, `filter`, `any`, `mapMaybe`, `foldM` em `aplicarTodas`), que escondem a recursão. A única função recursiva escrita à mão é `laco`, em `Main.hs`: o estado é um parâmetro, e cada volta do menu chama `laco` com o estado novo. Aqui a recursão é um **laço de controle**.

**Lógico.** A recursão aparece em `todos_livres_para/2`, que percorre uma lista de livros (caso base: lista vazia; caso recursivo: cabeça e resto), usada por `pode_levar_todos/2`. Aqui a recursão é **sobre uma estrutura de dados**, como é típico em Prolog. A repetição "para todos" do restante do programa não é recursão e sim backtracking (`findall`, `aggregate_all`, `forall`).

| | Haskell | Prolog |
|---|---|---|
| Recursão explícita | `laco` (menu) | `todos_livres_para/2` (lista) |
| Papel | Repetir enquanto o programa roda | Percorrer uma estrutura |
| Repetição no restante | `map`, `filter`, `foldM` | Backtracking, `findall`, `aggregate_all` |

## 5. Determinismo

**Funcional.** Praticamente tudo é **determinístico**: dada a mesma biblioteca e os mesmos argumentos, cada função devolve exatamente um valor (`emprestar 10 1 b` é sempre o mesmo resultado). Mesmo quando "o resultado são vários itens" (`consultarEmprestimos` devolve uma lista), é **um único valor** que contém vários. A única fonte de variação é a entrada e saída (`IO`), restrita ao `Main.hs`.

**Lógico.** Há partes **determinísticas** e partes que **produzem múltiplas soluções**:

- *Múltiplas soluções (de propósito):* `violacao/3` (uma por regra violada), `pode_pegar/2` (um livro por solução), `tem_emprestado/2` com o usuário livre, `quem_tem/2` (um livro pode estar com mais de um usuário quando há várias cópias) e `usuario_no_limite/1`. Quem as consome pode pedir só a primeira ou todas (`findall`).
- *Determinísticas (forçadas):* `emprestar/3` e `devolver/3` usam `->` (se-então-senão), `primeira_violacao/3` usa corte (`!`) e `devolver/3` usa `once(retract(...))`. Sem isso, o backtracking poderia tentar de novo uma operação que já alterou a base, registrando o empréstimo duas vezes.

O ponto importante: em Haskell o determinismo é a regra e o "não determinismo" precisa ser modelado como lista; em Prolog o não determinismo é a regra e o determinismo precisa ser imposto com corte ou `->`, justamente nas operações que alteram estado.

## 6. Legibilidade

**Prolog lê melhor as regras do problema.** `violacao/3` tem uma cláusula por regra da Etapa 1, e `pode_emprestar(U, L) :- \+ violacao(U, L, _).` lê quase como a frase "pode emprestar se não há violação". Quem lê o código vê o **significado** do domínio, sem precisar acompanhar o fluxo.

**Haskell lê melhor o fluxo de dados e o contrato.** A assinatura `emprestar :: CodigoUsuario -> CodigoLivro -> Biblioteca -> Either Erro Biblioteca` já diz o que entra, o que sai e que pode falhar. Em Prolog o equivalente (quais argumentos são de entrada e quais de saída) só existe em comentário: `disponiveis(1, D)` e `disponiveis(L, 2)` são chamadas válidas, mas não é óbvio quais fazem sentido.

**Pontos fracos de cada um.** Em Prolog, a negação por falha exige cuidado (`\+` só é confiável com argumentos ligados; por isso `pode_pegar/2` escolhe o livro antes de aplicar `pode_emprestar/2`) e `assertz`/`retract` escondem a mudança de estado. Em Haskell, as atualizações de registro e o encadeamento `>>=` exigem familiaridade com `Either` e com o `do` para serem lidos com facilidade.

## 7. Manutenção

**Adicionar uma regra nova** (por exemplo, bloquear usuário com pendência):

- *Haskell:* escrever uma função do tipo `Regra`, acrescentar uma constante em `Erro` e incluí-la em `regrasPadrao`. `emprestarCom` não muda. Se esquecer a mensagem em `mensagem`, o GHC avisa sobre o padrão não coberto (com `-Wall`).
- *Prolog:* escrever uma cláusula de `violacao/3` e um fato `mensagem/2`. `emprestar/3` e `pode_emprestar/2` não mudam. Se esquecer a mensagem, nada avisa: `explicar/1` apenas falha.

**Mudar a representação dos dados** (por exemplo, guardar histórico de devoluções):

- *Haskell:* alterar o tipo; o compilador aponta cada trecho que precisa de ajuste.
- *Prolog:* alterar a aridade de um fato quebra, **sem aviso**, toda cláusula que o usa com a aridade antiga (a unificação simplesmente deixa de funcionar).

**Adicionar uma consulta nova:**

- *Prolog:* geralmente é grátis ou quase: `quem_tem/2`, `livro_esgotado/1` e `usuario_no_limite/1` são regras curtas sobre fatos que já existem.
- *Haskell:* é uma função nova, escrita do zero.

Em resumo: Prolog é mais fácil de **estender com regras e perguntas**; Haskell é mais seguro para **refatorar** a estrutura.

## 8. Expressividade

**Onde o funcional foi mais expressivo**

- **Composição de operações e de estado:** `aplicarTodas` aplica uma lista de operações ao estado com `foldM`, e `emprestar 10 1 b >>= devolver 10 1` encadeia duas operações com propagação automática do erro.
- **Estado imutável:** em caso de erro, a biblioteca anterior continua exatamente como estava, sem desfazer nada (atomicidade "de graça"). Em Prolog, a base é global e mutável.
- **Erro no tipo:** `Either Erro Biblioteca` obriga quem chama a tratar sucesso e falha.
- **Testes:** os casos são comparações de valores (`emprestar 10 1 cenarioBase == ...`), sem reconstruir estado global.

**Onde o lógico foi mais expressivo**

- **Regras de negócio como relação:** uma cláusula por regra, sem se preocupar com a ordem de execução.
- **Consultas em várias direções com a mesma definição:** `livro/3` e `tem_emprestado/2` respondem a perguntas diferentes conforme quais argumentos estão livres.
- **Enumerar soluções:** `pode_pegar/2` e `motivos_recusa/3` (todas as razões de uma recusa, na ordem das cláusulas) saem sem código adicional.
- **Informação derivada:** `disponiveis/2` é consequência dos fatos; nenhum contador precisa ser mantido coerente.

**Onde cada um foi menos expressivo.** Haskell: perguntas de "enumerar tudo que satisfaz" exigem escrever a busca. Prolog: registrar que algo aconteceu (`assertz`/`retract`) e garantir que uma operação só ocorra uma vez (corte, `->`) são trechos menos naturais e mais frágeis.

## 9. Conclusão

Nenhum dos dois paradigmas foi simplesmente melhor. Cada um se mostrou mais forte em um tipo de tarefa neste projeto:

| Situação | Mais adequado | Por quê |
|---|---|---|
| Escrever e ler as **regras do domínio** | Lógico | Uma cláusula por regra, quase igual ao texto da Etapa 1 |
| Fazer **perguntas variadas** sobre os dados | Lógico | A mesma relação responde em várias direções e enumera soluções |
| **Mudar o estado** com segurança (cadastro, empréstimo, devolução) | Funcional | Estado imutável, erro como valor, sem efeito colateral nas regras |
| **Refatorar** a estrutura dos dados | Funcional | O compilador acusa os trechos afetados |
| **Estender com novas regras** | Empate | Nos dois, é adicionar uma peça sem alterar as existentes |
| Testar | Funcional (levemente) | Funções puras comparadas por valor; em Prolog é preciso reconstruir a base a cada caso |
| **Explicar** uma recusa (todos os motivos) | Lógico | Backtracking coleta as violações sem código extra |

Um sistema real desta biblioteca poderia combinar os dois: o núcleo de **decisão** ("este empréstimo é possível? por quê não?") em estilo lógico, e a **evolução do estado** (registrar o empréstimo, devolver) em estilo funcional. O que decide a escolha não é o paradigma em si, e sim o que predomina no problema: **consultar e raciocinar sobre relações** favorece o lógico, e **transformar dados de forma previsível e segura** favorece o funcional.

### O que não mudou

As regras de negócio (limite de 3 livros, sem título duplicado, cópia disponível, devolução só do que foi emprestado), as mensagens de erro, a ordem em que as violações são verificadas e o conjunto dos 15 casos de teste foram os mesmos em C, Java, Haskell e Prolog. O que mudou foi onde cada decisão "mora" no código.
