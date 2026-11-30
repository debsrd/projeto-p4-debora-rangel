/*  biblioteca.pl

    Sistema de Emprestimo de Livros de uma Biblioteca (Etapa 7 - paradigma logico).
    Linguagem: SWI-Prolog.

    Aqui o dominio e descrito por FATOS e REGRAS. Em vez de escrever "os passos"
    de um emprestimo, descreve-se QUANDO um emprestimo e valido: a regra
    violacao/3 diz em que situacoes ele e recusado, e pode_emprestar/2 diz
    que ele e possivel se NAO existe nenhuma violacao (negacao por falha).
    A interface do sistema sao as proprias CONSULTAS feitas ao interpretador.

    Relacoes principais
      livro(Codigo, Titulo, CopiasTotais)     fato (dinamico)
      usuario(Codigo, Nome)                   fato (dinamico)
      emprestimo(Usuario, Livro)              fato (dinamico): emprestimo ATIVO
      disponiveis(Livro, N)                   derivada: copias totais - emprestimos ativos
      violacao(Usuario, Livro, Motivo)        regra: por que o emprestimo seria recusado
      pode_emprestar(Usuario, Livro)          regra: nao ha violacao
      pode_pegar(Usuario, Livro)              gera os livros que o usuario pode pegar agora
      titulos_emprestados(Usuario, Titulos)   lista dos titulos que o usuario tem
      emprestar/3, devolver/3                 registram o evento (unico ponto que altera fatos)

    Como usar:
      swipl biblioteca.pl                          abre o interpretador para consultas
      swipl -g validar -t halt biblioteca.pl       roda os 15 casos da Etapa 2
*/

:- dynamic livro/3, usuario/2, emprestimo/2.

% ---------------------------------------------------------------------
% Parametro do problema (um fato como qualquer outro)
% ---------------------------------------------------------------------

limite_emprestimos(3).

% ---------------------------------------------------------------------
% Cenario inicial (fatos). cenario_base/0 recarrega estes fatos como
% base de conhecimento corrente e descarta qualquer emprestimo.
% ---------------------------------------------------------------------

base_livro(1, 'Dom Casmurro', 2).
base_livro(2, 'O Cortico', 3).
base_livro(3, 'Vidas Secas', 1).
base_livro(4, 'Iracema', 1).
base_livro(5, 'Capitaes da Areia', 4).

base_usuario(10, 'Ana').
base_usuario(20, 'Bruno').

cenario_base :-
    retractall(livro(_, _, _)),
    retractall(usuario(_, _)),
    retractall(emprestimo(_, _)),
    forall(base_livro(Cod, Titulo, Copias), assertz(livro(Cod, Titulo, Copias))),
    forall(base_usuario(CodU, Nome), assertz(usuario(CodU, Nome))).

:- initialization(cenario_base).

% ---------------------------------------------------------------------
% Relacoes DERIVADAS: nada e "decrementado". O numero de copias
% disponiveis e uma consequencia dos fatos livro/3 e emprestimo/2.
% ---------------------------------------------------------------------

total_emprestimos(Usuario, N) :-
    aggregate_all(count, emprestimo(Usuario, _), N).

disponiveis(Livro, Disponiveis) :-
    livro(Livro, _, Total),
    aggregate_all(count, emprestimo(_, Livro), Emprestadas),
    Disponiveis is Total - Emprestadas.

% O usuario U tem emprestado o titulo T. Com U livre, enumera (backtracking)
% todos os pares usuario/titulo; com T livre, enumera os titulos de U.
tem_emprestado(Usuario, Titulo) :-
    emprestimo(Usuario, Livro),
    livro(Livro, Titulo, _).

titulos_emprestados(Usuario, Titulos) :-
    usuario(Usuario, _),
    findall(Titulo, tem_emprestado(Usuario, Titulo), Titulos).

quem_tem(Livro, Nome) :-
    emprestimo(Usuario, Livro),
    usuario(Usuario, Nome).

livro_esgotado(Livro) :-
    livro(Livro, _, _),
    disponiveis(Livro, D),
    D =< 0.

usuario_no_limite(Usuario) :-
    usuario(Usuario, _),
    total_emprestimos(Usuario, N),
    limite_emprestimos(Max),
    N >= Max.

% ---------------------------------------------------------------------
% As regras do problema (Etapa 1) como uma unica relacao.
% violacao(U, L, Motivo): emprestar L a U violaria a regra Motivo.
% A ORDEM das clausulas e a ordem de verificacao usada nas demais
% implementacoes (existencia, disponibilidade, limite, duplicidade).
% ---------------------------------------------------------------------

violacao(_, Livro, livro_nao_encontrado) :-
    \+ livro(Livro, _, _).
violacao(Usuario, _, usuario_nao_encontrado) :-
    \+ usuario(Usuario, _).
violacao(Usuario, Livro, livro_indisponivel) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    disponiveis(Livro, D),
    D =< 0.
violacao(Usuario, Livro, limite_atingido) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    total_emprestimos(Usuario, N),
    limite_emprestimos(Max),
    N >= Max.
violacao(Usuario, Livro, titulo_ja_emprestado) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    emprestimo(Usuario, Livro).

% Negacao por falha: "pode" significa "nao se consegue provar nenhuma violacao".
pode_emprestar(Usuario, Livro) :-
    \+ violacao(Usuario, Livro, _).

% Gera (por backtracking) os livros que o usuario pode pegar agora. O livro
% e escolhido ANTES da negacao: \+ so e confiavel com argumentos ja ligados.
pode_pegar(Usuario, Livro) :-
    usuario(Usuario, _),
    livro(Livro, _, _),
    pode_emprestar(Usuario, Livro).

% Todas as violacoes de uma vez: findall percorre todas as solucoes de violacao/3.
motivos_recusa(Usuario, Livro, Motivos) :-
    findall(Motivo, violacao(Usuario, Livro, Motivo), Motivos).

% Primeira violacao apenas: o corte (!) descarta as demais solucoes.
primeira_violacao(Usuario, Livro, Motivo) :-
    violacao(Usuario, Livro, Motivo),
    !.

% Recursao sobre lista: o usuario pode levar TODOS estes livros de uma vez?
pode_levar_todos(Usuario, Livros) :-
    usuario(Usuario, _),
    is_set(Livros),
    todos_livres_para(Usuario, Livros),
    length(Livros, K),
    total_emprestimos(Usuario, N),
    limite_emprestimos(Max),
    N + K =< Max.

todos_livres_para(_, []).
todos_livres_para(Usuario, [Livro|Resto]) :-
    livro(Livro, _, _),
    disponiveis(Livro, D),
    D > 0,
    \+ emprestimo(Usuario, Livro),
    todos_livres_para(Usuario, Resto).

% ---------------------------------------------------------------------
% Operacoes: registram o evento (unico ponto em que a base de fatos muda).
% O resultado e ok ou erro(Motivo), devolvido por UNIFICACAO no ultimo argumento.
% ---------------------------------------------------------------------

cadastrar_livro(Codigo, Titulo, Copias, Resultado) :-
    (   livro(Codigo, _, _)
    ->  R = erro(livro_ja_cadastrado)
    ;   \+ ( integer(Copias), Copias >= 0 )
    ->  R = erro(copias_invalidas)
    ;   assertz(livro(Codigo, Titulo, Copias)),
        R = ok
    ),
    Resultado = R.

cadastrar_usuario(Codigo, Nome, Resultado) :-
    (   usuario(Codigo, _)
    ->  R = erro(usuario_ja_cadastrado)
    ;   assertz(usuario(Codigo, Nome)),
        R = ok
    ),
    Resultado = R.

emprestar(Usuario, Livro, Resultado) :-
    (   primeira_violacao(Usuario, Livro, Motivo)
    ->  R = erro(Motivo)
    ;   assertz(emprestimo(Usuario, Livro)),
        R = ok
    ),
    Resultado = R.

devolver(Usuario, Livro, Resultado) :-
    (   violacao_devolucao(Usuario, Livro, Motivo)
    ->  R = erro(Motivo)
    ;   once(retract(emprestimo(Usuario, Livro))),
        R = ok
    ),
    Resultado = R.

violacao_devolucao(_, Livro, livro_nao_encontrado) :-
    \+ livro(Livro, _, _).
violacao_devolucao(Usuario, _, usuario_nao_encontrado) :-
    \+ usuario(Usuario, _).
violacao_devolucao(Usuario, Livro, emprestimo_nao_encontrado) :-
    livro(Livro, _, _),
    usuario(Usuario, _),
    \+ emprestimo(Usuario, Livro).

% ---------------------------------------------------------------------
% Mensagens (relacao Motivo -> Texto) e uma ajuda para imprimir resultados
% ---------------------------------------------------------------------

mensagem(livro_ja_cadastrado, 'Ja existe um livro cadastrado com esse codigo.').
mensagem(usuario_ja_cadastrado, 'Ja existe um usuario cadastrado com esse codigo.').
mensagem(copias_invalidas, 'O numero de copias nao pode ser negativo.').
mensagem(livro_nao_encontrado, 'Livro nao encontrado/cadastrado.').
mensagem(usuario_nao_encontrado, 'Usuario nao encontrado/cadastrado.').
mensagem(livro_indisponivel, 'O livro esta indisponivel no momento.').
mensagem(titulo_ja_emprestado, 'O usuario ja possui uma copia desse titulo emprestada.').
mensagem(emprestimo_nao_encontrado, 'Nao ha emprestimo correspondente a essa devolucao.').
mensagem(limite_atingido, Texto) :-
    limite_emprestimos(Max),
    format(atom(Texto), 'O usuario atingiu o limite de ~w livros emprestados.', [Max]).

explicar(ok) :-
    format("Operacao realizada com sucesso.~n").
explicar(erro(Motivo)) :-
    mensagem(Motivo, Texto),
    format("~w~n", [Texto]).

% ---------------------------------------------------------------------
% Validacao: os 15 casos da Etapa 2 como FATOS caso(Id, Descricao, Preparo, Verificacao).
% Preparo: lista de objetivos que devem ser verdadeiros (montam o estado).
% Verificacao: objetivo que deve ser verdadeiro ao final.
% ---------------------------------------------------------------------

caso('NORM-01', 'Livro 1 cadastrado com 2 copias disponiveis',
     [],
     disponiveis(1, 2)).
caso('NORM-02', 'Usuario 10 ja cadastrado (cadastro original valido)',
     [],
     cadastrar_usuario(10, 'Ana Duplicada', erro(usuario_ja_cadastrado))).
caso('NORM-03', 'Emprestimo do livro 1 ao usuario 10 e livro 1 passa a ter 1 copia',
     [emprestar(10, 1, ok)],
     disponiveis(1, 1)).
caso('NORM-04', 'Disponibilidade do livro 1 sem emprestimos (2 copias)',
     [],
     disponiveis(1, 2)).
caso('NORM-05', 'Usuario 10 possui apenas Dom Casmurro emprestado',
     [emprestar(10, 1, ok)],
     titulos_emprestados(10, ['Dom Casmurro'])).
caso('NORM-06', 'Devolucao registrada, livro 1 volta a 2 copias e usuario sem emprestimos',
     [emprestar(10, 1, ok), devolver(10, 1, ok)],
     ( disponiveis(1, 2), titulos_emprestados(10, []) )).
caso('NORM-07', 'Segundo titulo diferente emprestado (2 emprestimos ativos)',
     [emprestar(10, 1, ok), emprestar(10, 2, ok)],
     titulos_emprestados(10, ['Dom Casmurro', 'O Cortico'])).
caso('NORM-08', 'Terceiro titulo emprestado (limite maximo valido)',
     [emprestar(10, 1, ok), emprestar(10, 2, ok), emprestar(10, 3, ok)],
     titulos_emprestados(10, ['Dom Casmurro', 'O Cortico', 'Vidas Secas'])).
caso('NORM-09', 'Livros 4 (1 copia) e 5 (4 copias) cadastrados',
     [],
     ( disponiveis(4, 1), disponiveis(5, 4) )).
caso('NORM-10', 'Usuario 20 sem emprestimos (lista vazia)',
     [],
     titulos_emprestados(20, [])).
caso('LIM-01', 'Quarto emprestimo recusado por limite atingido',
     [emprestar(10, 1, ok), emprestar(10, 2, ok), emprestar(10, 3, ok)],
     emprestar(10, 4, erro(limite_atingido))).
caso('LIM-02', 'Emprestimo recusado por livro indisponivel',
     [emprestar(10, 3, ok)],
     emprestar(20, 3, erro(livro_indisponivel))).
caso('LIM-03', 'Segunda copia do mesmo titulo recusada para o mesmo usuario',
     [emprestar(10, 1, ok)],
     emprestar(10, 1, erro(titulo_ja_emprestado))).
caso('INV-01', 'Emprestimo recusado: livro com codigo inexistente',
     [],
     emprestar(10, 999, erro(livro_nao_encontrado))).
caso('INV-02', 'Devolucao recusada: emprestimo inexistente para o par usuario/livro',
     [],
     devolver(10, 5, erro(emprestimo_nao_encontrado))).

resultado_caso(Id, Status) :-
    caso(Id, Descricao, Preparo, Verificacao),
    cenario_base,
    (   catch(( maplist(call, Preparo), call(Verificacao) ), _, fail)
    ->  Status = pass, Rotulo = 'PASS'
    ;   Status = fail, Rotulo = 'FAIL'
    ),
    format("[~w] ~w - ~w~n", [Rotulo, Id, Descricao]).

validar :-
    format("=== Validacao da implementacao logica (Etapa 7) ===~n"),
    format("Casos de teste baseados em testes/casos.md (Etapa 2)~n~n"),
    findall(Status, resultado_caso(_, Status), Todos),
    length(Todos, Total),
    include(==(pass), Todos, Passaram),
    length(Passaram, P),
    format("~n=== Resultado final: ~w/~w testes passaram ===~n", [P, Total]),
    cenario_base,
    P =:= Total.
