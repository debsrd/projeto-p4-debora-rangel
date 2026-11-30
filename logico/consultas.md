# ETAPA 07 — Implementação Lógica (Prolog)

**Tag:** `[P4-ETAPA-07]`
**Linguagem:** Prolog (SWI-Prolog)
**Arquivos:** `logico/biblioteca.pl` (base de conhecimento, regras e casos de teste), `logico/consultas.md` (este documento)

## 1. Como executar

A partir da pasta `logico/`:

- `swipl biblioteca.pl` abre o interpretador com a base já carregada; as consultas deste documento são digitadas ali, no prompt `?-`.
- `swipl -g validar -t halt biblioteca.pl` roda os 15 casos da Etapa 2 e mostra `PASS`/`FAIL` para cada um.

Em Prolog a interface do sistema são **as próprias consultas**: não existe menu nem laço de leitura. Quem usa o sistema pergunta, e o interpretador responde provando (ou não) o objetivo.

Observação sobre a saída: quando uma consulta tem mais de uma resposta, o SWI-Prolog pode mostrar `;` ou esperar que você aperte `;` ou Enter para ver as demais. Nas consultas abaixo, mostro a resposta completa.

## 2. Como o problema foi modelado

| Elemento do paradigma | Onde aparece em `biblioteca.pl` |
|---|---|
| **Fatos** | `livro(Codigo, Titulo, Copias)`, `usuario(Codigo, Nome)`, `emprestimo(Usuario, Livro)`, `limite_emprestimos(3)`, `base_livro/3`, `base_usuario/2`, `mensagem/2`, e os 15 `caso/4` |
| **Regras** | `violacao/3`, `pode_emprestar/2`, `pode_pegar/2`, `disponiveis/2`, `usuario_no_limite/1`, `livro_esgotado/1`... |
| **Relações** | Cada predicado descreve uma relação, não uma função: `livro/3` responde "qual o título do livro 1?" e também "qual o código de Iracema?" |
| **Variáveis lógicas** | `Titulo`, `Codigo`, `Motivos`, `R`... começam vazias e são preenchidas pela prova, não por atribuição |
| **Consultas** | Seção 4 deste documento |
| **Unificação** | Resultado por unificação: `emprestar(10, 1, R)` produz `R = ok` ou `R = erro(Motivo)`. O mesmo vale para os padrões de cabeça de cláusula |
| **Recursão** | `todos_livres_para/2`, que percorre uma lista de livros; e `pode_levar_todos/2`, que a usa |
| **Busca e backtracking** | `pode_pegar/2` testa livro por livro até esgotar as possibilidades; `tem_emprestado/2` enumera todos os empréstimos; `findall/3` coleta todas as soluções |
| **Corte (`!`)** | `primeira_violacao/3`: depois de achar a primeira regra violada, descarta as outras |
| **Negação por falha (`\+`)** | `pode_emprestar/2` ("pode, se não há violação") e as regras que testam ausência de livro, usuário ou empréstimo |

### A ideia central

Nas outras implementações, **emprestar** era um procedimento: validar, decrementar cópia, registrar. Aqui o foco é a pergunta: *quais relações precisam ser verdadeiras para que o empréstimo seja possível?* A resposta é a relação `violacao/3`, escrita uma cláusula por regra da Etapa 1:

```prolog
violacao(Usuario, Livro, limite_atingido) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    total_emprestimos(Usuario, N),
    limite_emprestimos(Max),
    N >= Max.
```

E um empréstimo é possível quando **não se consegue provar nenhuma violação**:

```prolog
pode_emprestar(Usuario, Livro) :- \+ violacao(Usuario, Livro, _).
```

Duas consequências concretas:

1. **Nada é decrementado.** As cópias disponíveis são *derivadas*: `disponiveis(L, D)` calcula "cópias totais menos empréstimos ativos". Devolver um livro é apenas remover o fato `emprestimo(U, L)`; o número de cópias "volta" porque a relação continua verdadeira com o fato a menos.
2. **A mesma regra responde várias perguntas.** `pode_emprestar` verifica um pedido, `pode_pegar` lista os livros possíveis para um usuário, e `motivos_recusa` lista todas as razões de uma recusa. A Etapa 1 já antecipava esta pergunta: *"quais livros o usuário X pode pegar emprestado agora?"* (consulta 11).

### Por que não é uma implementação imperativa escondida

Não há laços, contadores nem variáveis reatribuídas. Toda a lógica do problema está em regras que o interpretador usa para **provar** objetivos.

Há apenas dois pontos de efeito sobre a base de fatos: `assertz` (em `cadastrar_livro/4`, `cadastrar_usuario/3` e `emprestar/3`) e `retract` (em `devolver/3`). Eles são o jeito padrão de Prolog registrar que algo aconteceu; as regras que decidem *se* aquilo pode acontecer continuam sendo relações. O `explicar/1` e o executor de testes (`validar/0`) usam `format` apenas para imprimir.

## 3. Estado inicial usado nas consultas

Com `?- cenario_base.` a base volta a ter:

| Livros | Cópias | | Usuários |
|---|---|---|---|
| 1 — Dom Casmurro | 2 | | 10 — Ana |
| 2 — O Cortico | 3 | | 20 — Bruno |
| 3 — Vidas Secas | 1 | | |
| 4 — Iracema | 1 | | |
| 5 — Capitaes da Areia | 4 | | |

Nenhum empréstimo ativo.

## 4. Consultas

### Grupo A — cenário base (`?- cenario_base.`)

**1.** `?- livro(1, Titulo, Copias).`
- **Resultado:** `Titulo = 'Dom Casmurro', Copias = 2.`
- **Explicação:** unificação direta com o fato; as variáveis lógicas são preenchidas com os valores do fato.

**2.** `?- livro(Codigo, 'Iracema', _).`
- **Resultado:** `Codigo = 4.`
- **Explicação:** a mesma relação `livro/3` usada "ao contrário": em vez de perguntar o título, pergunta o código. Em C ou Java seria preciso escrever outra função de busca.

**3.** `?- findall(T, livro(_, T, _), Titulos).`
- **Resultado:** `Titulos = ['Dom Casmurro', 'O Cortico', 'Vidas Secas', 'Iracema', 'Capitaes da Areia'].`
- **Explicação:** `findall` explora por backtracking todos os fatos que satisfazem `livro/3` e junta os títulos numa lista.

**4.** `?- disponiveis(1, D).`
- **Resultado:** `D = 2.`
- **Explicação:** regra derivada: 2 cópias totais menos 0 empréstimos ativos.

**5.** `?- titulos_emprestados(20, Titulos).`
- **Resultado:** `Titulos = [].`
- **Explicação:** Bruno existe e não tem empréstimos; a lista vazia é uma resposta válida (o usuário é conhecido, ao contrário de um código inexistente, que falharia).

### Grupo B — Ana empresta o livro 1 (`?- cenario_base.`, depois a consulta 6)

**6.** `?- emprestar(10, 1, R).`
- **Resultado:** `R = ok.`
- **Explicação:** nenhuma regra é violada, então o evento `emprestimo(10, 1)` é registrado e `R` é unificada com `ok`.

**7.** `?- disponiveis(1, D).`
- **Resultado:** `D = 1.`
- **Explicação:** nenhuma cópia foi "decrementada". O novo fato `emprestimo(10, 1)` faz a regra derivada dar 2 − 1.

**8.** `?- titulos_emprestados(10, Titulos).`
- **Resultado:** `Titulos = ['Dom Casmurro'].`
- **Explicação:** `tem_emprestado/2` combina `emprestimo/2` e `livro/3` por unificação do código do livro.

**9.** `?- emprestar(10, 1, R).`
- **Resultado:** `R = erro(titulo_ja_emprestado).`
- **Explicação:** o livro ainda tem cópia e Ana está abaixo do limite, mas `violacao/3` prova `titulo_ja_emprestado`. Como `primeira_violacao/3` usa corte, só a primeira violação é devolvida e nenhum fato novo é criado.

**10.** `?- quem_tem(1, Nome).`
- **Resultado:** `Nome = 'Ana'.`
- **Explicação:** consulta "ao contrário" de `tem_emprestado`: dado o livro, descobre quem o tem.

**11.** `?- findall(L, pode_pegar(10, L), Livros).`
- **Resultado:** `Livros = [2, 3, 4, 5].`
- **Explicação:** responde à pergunta da Etapa 1, "quais livros o usuário X pode pegar emprestado agora?". `pode_pegar/2` percorre cada livro (backtracking) e aceita o que não tem violação (negação por falha). O livro 1 fica de fora porque Ana já o tem.

**12.** `?- pode_levar_todos(10, [2, 3]).`
- **Resultado:** `true.`
- **Explicação:** recursão sobre a lista: os livros 2 e 3 estão disponíveis e Ana não os tem. Com 1 empréstimo atual + 2 novos, chega a 3, que ainda respeita o limite.

**13.** `?- pode_levar_todos(10, [2, 3, 4]).`
- **Resultado:** `false.`
- **Explicação:** todos os livros estão disponíveis, mas 1 empréstimo atual + 3 novos daria 4, acima do limite de 3. A prova falha na comparação aritmética.

### Grupo C — Ana no limite (`?- cenario_base, emprestar(10,1,_), emprestar(10,2,_), emprestar(10,3,_).`)

**14.** `?- motivos_recusa(10, 3, Motivos).`
- **Resultado:** `Motivos = [livro_indisponivel, limite_atingido, titulo_ja_emprestado].`
- **Explicação:** o livro 3 tinha uma cópia (esgotada), Ana tem 3 empréstimos e já possui esse título. `findall` explora por backtracking **todas** as cláusulas de `violacao/3`, na ordem em que foram escritas.

**15.** `?- emprestar(10, 4, R).`
- **Resultado:** `R = erro(limite_atingido).`
- **Explicação:** o livro 4 está disponível, mas Ana já está no limite. Diferente da consulta 14, aqui o corte mantém só a primeira violação.

**16.** `?- usuario_no_limite(U).`
- **Resultado:** `U = 10.`
- **Explicação:** `U` fica livre, e o interpretador procura um usuário que satisfaça a regra (3 empréstimos ≥ limite 3). Bruno não satisfaz.

**17.** `?- livro_esgotado(L).`
- **Resultado:** `L = 3.`
- **Explicação:** só o livro 3 (1 cópia, emprestada) tem 0 cópias disponíveis.

**18.** `?- devolver(10, 3, R).` e em seguida `?- livro_esgotado(L).`
- **Resultado:** `R = ok.` e depois `false.`
- **Explicação:** a devolução remove o fato `emprestimo(10, 3)`. Sem outras mudanças, `livro_esgotado/1` deixa de ser provável, pois a disponibilidade é derivada dos fatos.

### Mensagens de erro

`?- emprestar(10, 4, R), explicar(R).` imprime `O usuario atingiu o limite de 3 livros emprestados.` e retorna `R = erro(limite_atingido).` As mensagens são os mesmos textos das outras implementações.

## 5. Como o raciocínio mudou

- **Imperativo:** "quais campos eu altero e em que ordem?"
- **POO:** "qual objeto é responsável por isso?"
- **Funcional:** "que transformação aplico à biblioteca?"
- **Lógico:** "que relações precisam ser verdadeiras para que esta consulta seja satisfeita?"

O código deixou de dizer **como** decidir um empréstimo e passou a dizer **o que** significa um empréstimo ser válido. O "como" (a ordem de tentativa das cláusulas, o backtracking, a unificação) fica a cargo do mecanismo de inferência do Prolog.

## 6. Limites e custos observados

- **Sem histórico de devoluções:** como na versão funcional, devolver apaga o fato do empréstimo; as regras e os 15 casos da Etapa 2 não dependem do histórico.
- **Ordem das cláusulas importa:** a ordem de `violacao/3` define qual violação é a "primeira" (existência, disponibilidade, limite, duplicidade), igual às outras implementações. Em Prolog isso é parte do significado do programa.
- **Negação por falha exige cuidado:** `\+` só é confiável com argumentos já ligados. Por isso `pode_pegar/2` escolhe o livro antes de aplicar `pode_emprestar/2`.
- **Interface mínima:** não há menu. Para um usuário final seria preciso uma camada de leitura e escrita por cima, mas ela seria a parte imperativa do sistema.
