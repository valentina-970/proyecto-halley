:- ensure_loaded(pruebas_mapa).
:- begin_tests(preguntas).
:- use_module(preguntas).
:- use_module(mapa_prueba).

t(H,T) :- atom_concat('2041-06-14T',H,A),atom_concat(A,'Z',T).
paso(Id,P,M,H,E) :- t(H,T),E=_{id:Id,tipo:paso_puerta,ts:T,margen_s:0,
    persona:_{estado:resuelta,candidatos:[P]},datos:_{tarjeta:P,desde:'LAB-B',hacia:M,resultado:'OK'}}.
base(S) :- puertas(Ps), paso(e1,irene,'GEN','01:20:33',E),
    S=_{estacion:Ps,personal:[_{tarjeta:irene,accesos:['P4']},_{tarjeta:lucas,accesos:['P7']}],eventos:[E]}.
qmod(M,H,Q) :- t(H,T),Q=_{tipo:quien_en_modulo,modulo:M,desde:T,hasta:T}.
qruta(A,B,H,Q) :- t('01:20:00',D),t(H,T),Q=_{tipo:recorrido_posible,origen:A,destino:B,desde:D,hasta:T}.
qtar(P,A,B,Q) :- t(A,D),t(B,H),Q=_{tipo:quien_uso_tarjeta,tarjeta:P,desde:D,hasta:H}.
qdonde(P,H,Q) :- t(H,T),Q=_{tipo:donde_persona,persona:P,t:T}.
agregar(S,E,N) :- N=S.put(eventos,[E|S.eventos]).
corte(S,N) :- t('01:21:00',T), agregar(S,_{id:c,tipo:corte_energia,ts:T,datos:_{afecta:['GEN']}},N).

test(entrada_anterior_sigue_vigente) :- base(S),qmod('GEN','01:30:00',Q),decidir(Q,S,R),R.resultado==confirmado,R.evidencia==[e1].
test(sin_posicion) :- base(S),qdonde(lucas,'01:30:00',Q),decidir(Q,S,R),R.resultado==desconocido.
test(lector_activo) :- base(S),qdonde(irene,'01:30:00',Q),decidir(Q,S,R),memberchk(_{modulo:'ALM',estado:imposible},R.modulos).
test(sin_lector) :- base(S),paso(e2,irene,'DOR','01:21:00',E),agregar(S,E,N),
    qmod('COM','01:23:00',Q),decidir(Q,N,R),R.resultado==posible.
test(corte_abre_sin_registro) :- base(S),corte(S,N),qmod('ALM','01:23:00',Q),decidir(Q,N,R),R.resultado==posible,memberchk(c,R.evidencia).
test(corte_no_teletransporta) :- base(S),corte(S,N),qdonde(irene,'01:22:59',Q),decidir(Q,N,R),memberchk(_{modulo:'ALM',estado:imposible},R.modulos).
test(restablecida_antes_de_entrada) :- base(S),corte(S,N),t('01:23:00',T),agregar(N,_{id:r,tipo:energia_restablecida,ts:T},N1),
    paso(e2,irene,'GEN','01:24:00',E),agregar(N1,E,N2),qmod('GEN','01:28:00',Q),decidir(Q,N2,R),R.resultado==confirmado.
test(palanca_hacia_exterior) :- base(S),qruta('GEN','EXT','01:24:00',Q),decidir(Q,S,R),R.resultado==posible,R.ruta==['GEN','ALM','EXT'].
test(tiempo_insuficiente) :- base(S),qruta('GEN','EXT','01:23:59',Q),decidir(Q,S,R),R.resultado==imposible.
test(sin_acceso) :- base(S),qruta('DOR','LAB-A','01:22:00',Q),decidir(Q,S,R),R.resultado==imposible.
test(hora_invalida) :- base(S),qdonde(irene,'25:88:00',Q),decidir(Q,S,R),R.resultado==desconocido.
test(intervalo_invertido) :- base(S),qtar(irene,'02:00:00','01:00:00',Q),decidir(Q,S,R),R.resultado==desconocido.
test(tarjeta_dentro_intervalo) :- base(S),qtar(irene,'01:20:00','01:21:00',Q),decidir(Q,S,R),R.resultado==confirmado,R.evidencia==[e1].
test(tarjeta_fuera_intervalo) :- base(S),qtar(irene,'01:21:00','01:30:00',Q),decidir(Q,S,R),R.resultado==desconocido,R.evidencia==[].
test(perdida_no_acredita_titular) :- base(S),t('01:10:00',T),agregar(S,_{id:b,tipo:bitacora,ts:T,datos:_{tarjeta_perdida:irene}},N),
    qtar(irene,'01:20:00','01:21:00',Q),decidir(Q,N,R),R.resultado==desconocido,R.evidencia==[b,e1].
test(denegada_no_es_desplazamiento) :- base(S),paso(e2,irene,'RAD','01:25:00',E),D=E.datos.put(resultado,'DENEGADO'),agregar(S,E.put(datos,D),N),
    qmod('GEN','01:30:00',Q),decidir(Q,N,R),R.resultado==confirmado,R.evidencia==[e1].
test(destinos_contradictorios) :- base(S),paso(e2,irene,'ALM','01:20:33',E),agregar(S,E,N),qmod('GEN','01:20:33',Q),decidir(Q,N,R),R.resultado==posible,R.evidencia==[e1,e2].
test(margen_solapa_sin_confirmar) :- base(S),S.eventos=[E],N=S.put(eventos,[E.put(margen_s,60)]),qtar(irene,'01:21:00','01:22:00',Q),decidir(Q,N,R),R.resultado==posible.
test(candidato_con_evidencia_independiente) :- base(S),t('01:10:00',T),agregar(S,_{id:b,tipo:bitacora,ts:T,datos:_{tarjeta_perdida:lucas}},N),
    paso(e2,lucas,'ALM','01:30:00',E),D=E.datos.put(desde,'GEN'),agregar(N,E.put(datos,D),N2),
    qtar(lucas,'01:29:00','01:31:00',Q),decidir(Q,N2,R),R.resultado==posible,R.personas=[F],F.id==irene,R.evidencia==[b,e1,e2].
test(conteo_no_identifica) :- base(S),t('01:30:00',T),N=S.put(eventos,[_{id:s,tipo:presencia,ts:T,datos:_{modulo:'GEN',personas:2}}]),
    qmod('GEN','01:30:00',Q),decidir(Q,N,R),R.resultado==desconocido.
test(paso_sin_lector) :- once(paso_admitido(_{id:'P1',lector:false},true,[],normal)).
test(paso_palanca) :- once(paso_admitido(_{puerta:'P8',lector:true},false,[],palanca)).
test(corte_no_abre_palanca) :- \+ paso_admitido(_{puerta:'P8',lector:true},true,[],corte).
test(lector_autorizado) :- once(paso_admitido(_{puerta:'P2',lector:true},false,['P2'],lector)).
test(lector_sin_acceso) :- \+ paso_admitido(_{puerta:'P2',lector:true},false,['P3'],lector).
test(radio_con_bateria) :- lectura_con_bateria(radio).
test(tarjeta_sin_bateria) :- \+ lectura_con_bateria(tarjetas).

% El anexo entrega la estacion como estacion.puertas con a/b en vez de
% modulo_1/modulo_2 y pregunta la tarjeta por un instante t.
anexo_puerta(P,_{id:P.puerta,a:P.modulo_1,b:P.modulo_2,lector:P.lector}).
base_anexo(S) :- base(B), puertas(Ps), maplist(anexo_puerta,Ps,As),
    S=B.put(estacion,_{puertas:As}).
test(anexo_estacion_puertas) :- base_anexo(S), qmod('GEN','01:30:00',Q),
    decidir(Q,S,R), R.resultado==confirmado.
test(anexo_ruta_a_b) :- base_anexo(S), t('01:20:00',D), t('01:24:00',H),
    Q=_{tipo:recorrido_posible,a:'GEN',b:'EXT',desde:D,hasta:H},
    decidir(Q,S,R), R.resultado==posible.
test(anexo_donde_con_t) :- base_anexo(S), qdonde(irene,'01:30:00',Q),
    decidir(Q,S,R), R.resultado==confirmado.
test(anexo_tarjeta_con_t) :- base_anexo(S), t('01:20:33',T),
    Q=_{tipo:quien_uso_tarjeta,tarjeta:irene,t:T},
    decidir(Q,S,R), R.resultado==confirmado, R.evidencia==[e1].
:- end_tests(preguntas).

:- begin_tests(http).
:- use_module(servidor).
:- use_module(library(http/http_client)).
:- use_module(library(http/http_json)).
:- use_module(library(http/thread_httpd)).
test(flujo_json,[setup(iniciar(P)),cleanup(http_stop_server(P,[]))]) :-
    format(atom(U),'http://localhost:~d/salud',[P]),http_get(U,Salud,[json_object(dict)]),Salud.estado=="ok",
    format(atom(V),'http://localhost:~d/consultar',[P]),plunit_preguntas:base(S),
    plunit_preguntas:qmod('GEN','01:30:00',Q),http_post(V,json(_{snapshot:S,pregunta:Q}),R,[json_object(dict)]),R.resultado=="confirmado".
:- end_tests(http).
