:- module(preguntas,[decidir/3, paso_admitido/4, lectura_con_bateria/1]).
:- use_module(mapa).
:- use_module(library(date)).
:- use_module(library(pairs)).

decidir(Q,S,R) :-
    ( catch(once((is_dict(S), is_list(S.personal), is_list(S.eventos),
                  normalizar_snapshot(S,N),
                  resolver(Q.tipo,Q,N,R))),error(_,_),fail) -> true
    ; salida(desconocido,[],[],'Pregunta, intervalo o snapshot no válido.',R) ).

salida(Estado,Personas,Ids,Texto,
    _{resultado:Estado,personas:Personas,evidencia:Ids,explicacion:Texto}).

% El contrato entrega la estación como lista de puertas; el anexo la entrega
% como estacion.puertas con id/a/b. Ambos formatos se reducen al mismo grafo.
normalizar_snapshot(S,N) :-
    puertas_snapshot(S,Ps0), maplist(normalizar_puerta,Ps0,Ps),
    ( is_list(S.personal) -> maplist(normalizar_persona,S.personal,Personas)
    ; Personas=[] ),
    N=S.put(estacion,Ps).put(personal,Personas).

puertas_snapshot(S,Ps) :-
    ( get_dict(estacion,S,Est), is_dict(Est) ->
        ( get_dict(puertas,Est,Ps) -> true ; Ps=[] )
    ; get_dict(estacion,S,Ps) ).

normalizar_puerta(P,_{puerta:Id,modulo_1:A,modulo_2:B,lector:L}) :-
    ( get_dict(puerta,P,Id) -> true ; get_dict(id,P,Id) ),
    ( get_dict(modulo_1,P,A) -> true ; get_dict(a,P,A) ),
    ( get_dict(modulo_2,P,B) -> true ; get_dict(b,P,B) ),
    ( get_dict(lector,P,L) -> true ; L=false ).

normalizar_persona(P,N) :-
    ( get_dict(tarjeta,P,T) -> true ; get_dict(id,P,T) ),
    N=P.put(tarjeta,T).

% El viaje de ida y vuelta rechaza también fechas que el parser normalizaría.
utc(A,T) :- atom(A), parse_time(A,iso_8601,T), stamp_date_time(T,Fecha,'UTC'), format_time(atom(A),'%FT%TZ',Fecha,posix).
instante_pregunta(Q,T) :-
    ( get_dict(t,Q,V) -> utc(V,T)
    ; get_dict(ts,Q,V) -> utc(V,T)
    ; get_dict(hora,Q,V) -> utc(V,T)
    ; get_dict(desde,Q,V) -> utc(V,T) ).
ventana(Q,D,H) :-
    ( get_dict(desde,Q,Desde), get_dict(hasta,Q,Hasta) ->
        utc(Desde,D), utc(Hasta,H)
    ; instante_pregunta(Q,D), H=D ),
    D=<H.
hora(E,T) :- utc(E.ts,T).
margen(E,M) :- (get_dict(margen_s,E,M) -> number(M), M>=0 ; M=0).
solapa(E,D,H) :- hora(E,T), margen(E,M), T-M=<H, T+M>=D.

origen_pregunta(Q,V) :- ( get_dict(origen,Q,V) -> true ; get_dict(a,Q,V) ).
destino_pregunta(Q,V) :- ( get_dict(destino,Q,V) -> true ; get_dict(b,Q,V) ).

resolver(recorrido_posible,Q,S,R) :-
    ventana(Q,D,H), Ps=S.estacion, origen_pregunta(Q,O), destino_pregunta(Q,Dest),
    modulo(Ps,O), modulo(Ps,Dest),
    findall(N-Ms-C,(camino(Ps,O,Dest,Ms,Ids), length(Ids,N),
                  ruta_permitida(Ids,S,D,H,C)),Rs), sort(Rs,Orden),
    segundos_por_puerta(K),
    ( Orden=[N-Ruta-Citas|_], N*K=<H-D -> Estado=posible,
      format(atom(Texto),'~d puertas a ~d s por puerta; es posibilidad física, no prueba de paso.',[N,K])
    ; Estado=imposible, Ruta=[], Citas=[], Texto='Ninguna ruta cumple los accesos y el tiempo disponible.' ),
    R=_{resultado:Estado,ruta:Ruta,personas:[],evidencia:Citas,explicacion:Texto}.

resolver(donde_persona,Q,S,R) :-
    instante_pregunta(Q,T), integrante(S,Q.persona),
    findall(_{modulo:M,estado:E}-Ids,(modulo_del_snapshot(S,M),ubicacion(S,Q.persona,T,M,E,Ids)),Pares),
    pairs_keys(Pares,Ms), pairs_values(Pares,Listas), append(Listas,I), sort(I,Ids),
    findall(E,(member(Item,Ms),E=Item.estado),Es), mejor(Es,Estado),
    ficha(Q.persona,Estado,Ids,F), respuesta([F],R0), R=R0.put(modulos,Ms).

resolver(quien_en_modulo,Q,S,R) :-
    ventana(Q,D,H), modulo(S.estacion,Q.modulo),
    findall(F,(integrante(S,P),findall(E-I,(instante(S,D,H,T),ubicacion(S,P,T,Q.modulo,E,I)),Resultados),
               resumen(Resultados,Estado,Ids), ficha(P,Estado,Ids,F)),Fs), respuesta(Fs,R).

resolver(quien_uso_tarjeta,Q,S,R) :-
    ventana(Q,D,H), atom(Q.tarjeta),
    findall(E,(member(E,S.eventos), E.tipo==paso_puerta,E.datos.tarjeta==Q.tarjeta,solapa(E,D,H)),Usos),
    findall(Id,(member(E,Usos),(Id=E.id;hora(E,T),perdida(S,Q.tarjeta,T,Id))),I), sort(I,Ids),
    findall(F,(integrante(S,P),findall(Est-J,(member(E,Usos),portador(S,E,P,E0,J),
                    hora(E,X),margen(E,M),(X-M>=D,X+M=<H -> Est=E0 ; Est=posible)),L),L\=[],
               resumen(L,Estado,Citas), ficha(P,Estado,Citas,F)),Fs), respuesta(Fs,R0),
    append(Ids,R0.evidencia,Todas),sort(Todas,C),
    R=R0.put(_{evidencia:C,explicacion:'El lector acredita uso de la credencial. La identidad requiere atribución no invalidada o evidencia independiente.'}).

integrante(S,P) :- member(Persona,S.personal),
    ( get_dict(tarjeta,Persona,P) -> true ; get_dict(id,Persona,P) ).

% Nucleo de movilidad del anexo. El segundo argumento indica si hay energia.
% Las puertas sin lector y la palanca de P8 se abren siempre; durante un corte
% se desbloquean las internas; en servicio normal un lector exige autorizacion.
id_puerta(P,Id) :- ( get_dict(puerta,P,Id) -> true ; get_dict(id,P,Id) ).
paso_admitido(Puerta,_,_,normal) :- Puerta.lector==false.
paso_admitido(Puerta,_,_,palanca) :- id_puerta(Puerta,'P8').
paso_admitido(Puerta,true,_,corte) :- \+ id_puerta(Puerta,'P8').
paso_admitido(Puerta,false,Accesos,lector) :-
    Puerta.lector==true, id_puerta(Puerta,Id), memberchk(Id,Accesos).

% La radio y la temperatura siguen registrando con bateria durante un corte.
lectura_con_bateria(Fuente) :- memberchk(Fuente,[radio,temperatura]).

% La pregunta pública no nombra persona: basta que una misma persona pueda
% atravesar toda la ruta. Un lector en servicio necesita su tarjeta autorizada.
ruta_permitida([],_,_,_,[]) :- !.
ruta_permitida(Ids,S,D,H,C) :- member(Persona,S.personal),
    recorrido(Ids,S,Persona.accesos,D,H,I),sort(I,C).
recorrido([],_,_,_,_,[]).
recorrido([Id|Ids],S,Acc,X,H,C) :- member(P,S.estacion), P.puerta==Id,
    ( memberchk(Id,Acc) -> Y=X,I=[] ; cruce(S,P,X,Y,I) ),
    segundos_por_puerta(K), Z is Y+K, Z=<H, recorrido(Ids,S,Acc,Z,H,J),append(I,J,C).
modulo_del_snapshot(S,M) :- setof(A,B^Id^conexion(S.estacion,A,B,Id),Ms), member(M,Ms).
instante(_,D,_,D).
instante(_,_,H,H).
instante(S,D,H,T) :- member(E,S.eventos), hora(E,X), member(Delta,[-1,0]), T is X+Delta,T>=D,T=<H.

perdida(S,P,T,Id) :- member(B,S.eventos), B.tipo==bitacora, get_dict(tarjeta_perdida,B.datos,P),
    hora(B,X), margen(B,M), X-M=<T, Id=B.id.
atribuido(S,E,P) :- E.persona.estado==resuelta,E.persona.candidatos=[P],hora(E,T),
    \+ perdida(S,E.datos.tarjeta,T,_).
portador(S,E,P,confirmado,[Id]) :- atribuido(S,E,P), Id=E.id.
portador(S,E,P,posible,Ids) :- \+ atribuido(S,E,_), hora(E,T),
    ubicacion(S,P,T,E.datos.desde,Est,I),memberchk(Est,[confirmado,posible]), sort([E.id|I],Ids).

% Último paso identificado y exacto. Dos destinos simultáneos se conservan
% como alternativas; una denegación o una medición ambiental no mueve a nadie.
anclas(S,P,T,X,Anclas) :-
    findall(Y-(M-Id),(member(E,S.eventos), E.tipo==paso_puerta,E.datos.resultado=='OK',
        atribuido(S,E,P),margen(E,0),hora(E,Y),Y=<T,M=E.datos.hacia,Id=E.id),L),
    keysort(L,Orden),last(Orden,X-_),findall(A,member(X-A,Orden),Anclas).

ubicacion(S,P,T,M,Estado,Ids) :-
    ( anclas(S,P,T,X,As) -> pairs_keys_values(As,Origenes,Citas),
      findall(D-I,(member(O,Origenes),silencioso(S,O,D,X,T,I)),Alcanzables),
      pairs_keys_values(Alcanzables,Ds,Is),sort(Ds,Unicos),
      aproximados(S,P,X,T,Aprox),
      ( Aprox\=[] -> Estado=posible ; Unicos==[M] -> Estado=confirmado ; memberchk(M,Unicos) -> Estado=posible ; Estado=imposible ),
      append(Is,J), append([Citas,J,Aprox],K),sort(K,Ids)
    ; aproximados(S,P,-1,T,Aprox), (Aprox=[] -> Estado=desconocido ; Estado=posible),Ids=Aprox ).

% Un paso no exacto que podría ser posterior invalida la certeza basada en
% el último paso exacto. No situamos el paso en el centro de su ventana.
aproximados(S,P,X,T,Ids) :- findall(Id,(member(E,S.eventos), E.tipo==paso_puerta,
    E.datos.resultado=='OK',margen(E,M),M>0,atribuido(S,E,P),hora(E,Y),Y+M>=X,Y-M=<T,Id=E.id),L),sort(L,Ids).

silencioso(S,O,D,X,T,Ids) :- modulo_del_snapshot(S,D), camino(S.estacion,O,D,_,Ps),
    avanzar(Ps,S,X,T,Ids).
avanzar([],_,_,_,[]).
avanzar([P|Ps],S,X,T,Ids) :- member(Pu,S.estacion), Pu.puerta==P,
    cruce(S,Pu,X,Y,I),segundos_por_puerta(K), Z is Y+K,Z=<T,
    avanzar(Ps,S,Z,T,J),append(I,J,Ids).

% Con energía, un lector autorizado también dejaría registro; no permite
% inferir una salida silenciosa. P8 admite palanca y P1/P6 carecen de lector.
cruce(_,Pu,X,X,[]) :-
    ( paso_admitido(Pu,true,_,normal) ; paso_admitido(Pu,true,_,palanca) ), !.
cruce(S,Pu,X,Y,[Id]) :- member(E,S.eventos), E.tipo==corte_energia,
    (memberchk(Pu.modulo_1,E.datos.afecta);memberchk(Pu.modulo_2,E.datos.afecta)),
    paso_admitido(Pu,true,_,corte),
    hora(E,C),Y is max(C,X), \+ (member(F,S.eventos),F.tipo==energia_restablecida,hora(F,H),H>=C,H=<Y),Id=E.id.

mejor(Es,E) :- member(E,[confirmado,posible,desconocido,imposible]),memberchk(E,Es),!.
mejor(_,desconocido).
resumen(L,E,Ids) :- pairs_keys(L,Es), mejor(Es,E), findall(I,(member(E-J,L),member(I,J)),Is),sort(Is,Ids).
ficha(P,E,Ids,_{id:P,estado:E,evidencia:Ids,explicacion:Texto}) :- razon(E,Texto).
razon(confirmado,'La evidencia identificada respalda la atribución.').
razon(posible,'Compatible con la evidencia, sin identificación única.').
razon(imposible,'El tiempo y los pasos disponibles excluyen esta ubicación.').
razon(desconocido,'Falta evidencia identificada suficiente.').
respuesta(Fs,_{resultado:E,personas:Fs,evidencia:Ids,explicacion:T}) :-
    findall(A,(member(F,Fs),A=F.estado),Es),mejor(Es,E),razon(E,T),
    findall(I,(member(F,Fs),member(I,F.evidencia)),Is),sort(Is,Ids).
