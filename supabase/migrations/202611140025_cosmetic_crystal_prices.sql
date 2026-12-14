-- Preços aprovados em 14/11/2026. Não altera saldos nem itens adquiridos.
begin;
update public.strider_frame_catalog as c set price=v.price, currency='crystals' from (values
 ('Branco',250),
 ('Verde',300),
 ('Azul',375),
 ('Rosa',450),
 ('Laranja',500),
 ('Violeta',600),
 ('Prata',750),
 ('Aqua',1000),
 ('Neon',1250),
 ('Cyber',2250),
 ('Cromo',1750),
 ('Aurora',2000),
 ('Eletrico',2500),
 ('Oceano',1100),
 ('Magenta',1500),
 ('Ouro',4000),
 ('Fogo',4500),
 ('Rubi',4250),
 ('Titanio',4750),
 ('Solar',5000),
 ('Obsidiana',5500),
 ('Diamante',6000)) as v(id,price) where c.id=v.id;
commit;
