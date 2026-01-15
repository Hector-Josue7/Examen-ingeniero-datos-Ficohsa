
create database bd_examen_ficohsa 
go
-- crear la base de datos sobre la base de datos master que es la principal,
-- en este caso el servidor que se utiliza es el servidor local que es localhost o 127.0.0.1
use bd_examen_ficohsa

-- Hacer join con buro y con clientes
create table buro_credito (
doc_id varchar(30) primary key,
score_buro smallint,
moras_12m tinyint,
deudas_total_hnl decimal(8,2),
consulta_ult_90d tinyint)

create table clientes_raw (
id_cliente varchar(30) primary key,
fecha_nacimiento date,
ingreso_mensual_declarado_hnl money,
segmento varchar(40)
) 

create table clientes_x_buro_credito(
    doc_id varchar(30), 
    id_cliente varchar(30),
    primary key (doc_id,id_cliente),
    foreign key(doc_id) references buro_credito(doc_id) on update cascade on delete cascade,
    foreign key(id_cliente) references clientes_raw(id_cliente) on update cascade on delete cascade
)

create table pagos_historicos (
id_contrato varchar(30) primary key,
id_cliente  varchar(30), -- clave foranea
fecha_pago date,
monto_pagado_hnl money, 
dias_atraso tinyint,
foreign key (id_cliente) references clientes_raw(id_cliente) on update cascade on delete cascade)

create table solicitudes_raw (
id_solicitud varchar(40) primary key,
id_cliente varchar(30), -- clave foranea
fecha_solicitud date,
monto_solicitado_hnl decimal(8,2),
canal varchar(40),
producto varchar(40),
plazo_meses smallint,
foreign key (id_cliente) references clientes_raw(id_cliente) on update cascade on delete cascade)

create table contratos_map (
Column1 varchar(30),  -- clave foranea
Column2 varchar(20)
foreign key (Column1) references pagos_historicos(id_contrato) on update cascade on delete cascade)



--- tabla que utilice para insertar los campos en la tabla clientes_buro_credito, ya que observo que esa es una relación de muchos a muchos
-- hay clientes que tienen buros de credito y hay clientes que no los tienen, la idea era agregar los que no tienen buro de credito
create table clientes_raw_v2 (
id_cliente varchar(30) primary key,
doc_id varchar(30),
fecha_nacimiento date,
ingreso_mensual_declarado_hnl money,
segmento varchar(40)
) 









