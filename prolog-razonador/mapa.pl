:- module(mapa, [conexion/4, modulo/2, camino/5, segundos_por_puerta/1]).

% Estimación del taller; no es una medición del caso.
segundos_por_puerta(120).

conexion(Puertas,A,B,Id) :-
    member(P,Puertas), Id=P.puerta,
    ((A=P.modulo_1,B=P.modulo_2);(A=P.modulo_2,B=P.modulo_1)).

modulo(Ps,M) :- once(conexion(Ps,M,_,_)). % M es entrada

% Enumera caminos simples, con módulos y puertas en orden de cruce.
camino(Ps,A,B,Modulos,Ids) :-
    modulo(Ps,A), modulo(Ps,B), pasos(Ps,A,B,[A],Modulos,Ids).

pasos(_,B,B,_,[B],[]).
pasos(Ps,A,B,Vistos,[A|Ms],[Id|Ids]) :-
    dif(A,B), conexion(Ps,A,C,Id), \+ memberchk(C,Vistos),
    pasos(Ps,C,B,[C|Vistos],Ms,Ids).
