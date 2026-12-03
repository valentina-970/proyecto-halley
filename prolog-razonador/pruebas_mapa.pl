:- begin_tests(mapa).
:- use_module(mapa).
:- use_module(mapa_prueba).
test(exterior, all(M-I == [['GEN','ALM','EXT']-['P7','P8']])) :-
    puertas(P), camino(P,'GEN','EXT',M,I).
test(anillo, true(N == 2)) :- puertas(P), findall(R,camino(P,'COM','GEN',R,_),Rs), length(Rs,N).
test(sentido_inverso) :- puertas(P), once(conexion(P,'ALM','GEN','P7')).
test(destino_aislado, [fail]) :- puertas(P), camino([_{puerta:x,modulo_1:a,modulo_2:b}|P],'GEN',a,_,_).
test(minutos_una_puerta, true(M == 2)) :- puertas(P), minutos(P,'COM','DOR',M).
test(minutos_dos_puertas, true(M == 4)) :- puertas(P), minutos(P,'GEN','EXT',M).
test(ruta_sin_destino, [fail]) :- puertas(P), ruta(P,'GEN','Z',['GEN'],_).
:- end_tests(mapa).
