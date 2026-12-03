:- module(servidor,[iniciar/1]).
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(filesex)).
:- use_module(library(time)).
:- use_module(preguntas).
:- http_handler(root(salud),salud,[method(get)]).
:- http_handler(root(consultar),consulta,[method(post)]).
:- initialization(main,main).

salud(_) :- reply_json_dict(_{servicio:prolog,estado:ok}).
consulta(Req) :-
    ( catch(http_read_json_dict(Req,D,[value_string_as(atom)]),_,fail), is_dict(D),
      get_dict(pregunta,D,Q),get_dict(snapshot,D,S) ->
      catch((call_with_time_limit(2,decidir(Q,S,R)),Codigo=200),time_limit_exceeded,
            (R=_{error:'SERVICIO_NO_DISPONIBLE',estado:'SERVICIO_NO_DISPONIBLE',
                 servicio:prolog},Codigo=503))
    ; R=_{resultado:desconocido,personas:[],evidencia:[],explicacion:'Se requieren pregunta y snapshot JSON.'},Codigo=400 ),
    reply_json_dict(R,[status(Codigo)]).

iniciar(Puerto) :- http_server(http_dispatch,[port(Puerto)]).
:- prolog_load_context(directory,Dir), directory_file_path(Dir,'../trabajo/pids',Pids),
   asserta(directorio_pid(Pids)).
main :- iniciar(8082), directorio_pid(Dir), make_directory_path(Dir),
    directory_file_path(Dir,'prolog.pid',Archivo), current_prolog_flag(pid,Pid),
    setup_call_cleanup(open(Archivo,write,F),writeln(F,Pid),close(F)),
    at_halt(catch(delete_file(Archivo),_,true)),thread_get_message(_).
