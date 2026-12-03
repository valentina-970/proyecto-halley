:- module(mapa_prueba,[puertas/1]).

% Topología de las semillas, exclusivamente para pruebas sin MySQL.
puertas(Ps) :- maplist(puerta, [p('P1','COM','DOR',false), p('P2','DOR','LAB-A',true),
    p('P3','LAB-A','LAB-B',true), p('P4','LAB-B','GEN',true), p('P5','GEN','RAD',true),
    p('P6','RAD','COM',false), p('P7','GEN','ALM',true), p('P8','ALM','EXT',true)], Ps).
puerta(p(P,A,B,L),_{puerta:P, modulo_1:A, modulo_2:B, lector:L}).
