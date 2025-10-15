
-- souhrn poskytnutých půjček v následujících dimenzích
    -- rok, čtvtletí, měsíc
    -- rok, čtvrtletí
    -- rok
    -- totální

-- dle časového rozdělení
select
    year(date) as rok,
    quarter(date) as kvartal,
    month(date) as mesic,
    count(loan_id) as pocet_pujcek
    from loan
group by year(date), quarter(date), month(date)
order by pocet_pujcek desc;

-- totální bez ohledu na období
select
    count(loan_id) as pocet_pujcek
from loan;

-- jako výsledek zobrazit následující info:
    -- celková výše úvěrů
    -- průměrná výše úvěru
    -- celkový počet poskytnutých půjček

select
    sum(amount) as celkova_vyse_uveru,
    avg(amount) as prumerna_vyse_uveru,
    count(loan_id) as celkovy_pocet_poskytnutych_uveru
from loan;


-- stav úvěru
select
    count(status) as status_pujcky,
    status
from loan
group by status;
-- předpokládám, že A a C jsou splacené a B a D nikoli (v tabulkách jsem nikde nenašla možnost napojit statusy (dle písmen) na konkrétní textové vyjádření)

-- analýza účetnictví - seřadit podle kritérií - v úvahu brát pouze plně splacené úvěry
    -- počet poskytnutých úvěrů (klesající)
    -- výše poskytnutých úvěrů (klesající)
    -- průměrná výše úvěru

select
    count(loan_id) as pocet_uveru,
    sum(amount) as vyse_uveru,
    avg(amount) as prumerny_uver,
    status
from loan
where status in ('A','C')
group by status
order by count(loan_id) desc, sum(amount) desc;


-- zůstatek plně splacených půjček, dle pohlaví klienta
select
    gender,
    sum(amount) as splacene_pujcky
from loan l
join account a on l.account_id = a.account_id
join disp d on a.account_id = d.account_id
join client c on d.client_id = c.client_id
where status in ('A','C')
group by gender;


-- analýza klienta - část 1
    -- kdo má více splacených půjček - ženy nebo muži
    -- jaký je průměrný věk dlužníka - rozdělit ženy a muži

select
    gender,
    count(amount) as splacene_pujcky
from loan l
join account a on l.account_id = a.account_id
join disp d on a.account_id = d.account_id
join client c on d.client_id = c.client_id
where status in ('A','C')
group by gender
order by count(amount) desc
limit 1;
-- více splacených půjček mají ženy

create or replace view data_dluznik as
    select
        gender,
        2024 - extract(year from birth_date) as vek

    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    where status in ('A','C')
    group by gender, vek;

select
    gender,
    avg(vek) as prumerny_vek
from data_dluznik
group by gender;
-- prumerny vek dluzniku

    select
        gender,
        avg(2024 - extract(year from birth_date)) as vek

    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    where status in ('A','C')
    group by gender;


-- analýza klienta - část 2 - jako klienty brát pouze vlastníky účtů
    -- která oblast má nejvíce klientů
    -- v jaké oblasti bylo splaceno nejvíce úvěrů
    -- v jaké oblasti byla nejvyšší částka (výše) splacených úvěrů

create or replace view analyza_2 as
    select
        di.district_id,
        count(c.client_id) as pocet_klientu
    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    join district di on c.district_id = di.district_id
    where status in ('A','C') and type = 'owner'
    group by di.district_id ;

select *
from analyza_2
group by analyza_2.district_id, analyza_2.pocet_klientu
limit 1;

create or replace view analyza_2_b as
    select
        di.district_id,
        count(c.client_id) as pocet_klientu,
        count(amount) as pocet_uveru
    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    join district di on c.district_id = di.district_id
    where status in ('A','C') and type = 'owner'
    group by di.district_id ;

select *
from analyza_2_b
group by district_id
order by pocet_uveru desc
limit 1;

create or replace view analyza_2_c as
    select
        di.district_id,
        sum(amount) as vyse_uveru
    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    join district di on c.district_id = di.district_id
    where status in ('A','C') and type = 'owner'
    group by di.district_id ;

select *
from analyza_2_c
group by district_id
order by vyse_uveru desc
limit 1;



-- analýza klienta - část 3
    -- použít předchozí dotaz a upravit tak, abych určila procento každého z okreu z celkové částky poskytnutých půjček
        -- -> úkolem je určit rozložení poskytnutých úvěrů dle regionů

create or replace view analyza_3 as
    select
        di.district_id,
        count(c.client_id) as pocet_klientu,
        sum(amount) as vyse_uveru,
        round(100.0 * sum(amount)/(select sum(amount) from loan l), 2) as procento_z_celku
    from loan l
    join account a on l.account_id = a.account_id
    join disp d on a.account_id = d.account_id
    join client c on d.client_id = c.client_id
    join district di on c.district_id = di.district_id
    where status in ('A','C') and type = 'owner'
    group by di.district_id ;

select *
from analyza_3
group by district_id
order by vyse_uveru desc;



-- výběr klient - část 1 (zůstatek na účtu je loan amount payments)
    -- klienti se zůstatkem na účtu vyšší než 1000
    -- klienti, kteří mají více než 5 úvěrů
    -- klienti, kteří se narodili po roce 1990

select
    amount,
    payments,
    birth_date,
    c.client_id,
    count(loan_id) as pocet_uveru
from client c
join disp d on c.client_id = d.client_id
join account a on d.account_id = a.account_id
join loan l on a.account_id = l.account_id
where d.type = 'OWNER'
    and amount > 1000
group by amount, payments, c.client_id, amount;

select
    amount,
    payments,
    birth_date,
    c.client_id,
    count(loan_id) as pocet_uveru
from client c
join disp d on c.client_id = d.client_id
join account a on d.account_id = a.account_id
join loan l on a.account_id = l.account_id
where d.type = 'OWNER'
    and (1900 + (birth_date / 10000)) > 1990
group by amount, payments, c.client_id, amount;

select
    amount,
    payments,
    birth_date,
    c.client_id,
    count(loan_id) as pocet_uveru
from client c
join disp d on c.client_id = d.client_id
join account a on d.account_id = a.account_id
join loan l on a.account_id = l.account_id
where d.type = 'OWNER'
    and amount > 1000
    and (1900 + (birth_date / 10000)) > 1990
group by amount, payments, c.client_id, amount
having count(loan_id) > 5;



-- výběr klient - část 2
    -- zjistit podmínku, která způsobila prázdné výsledky - analýzou

select
  -- Klienti narození po 1990
  (select count(*) from client c
   where (1900 + (c.birth_date / 10000)) > 1990) as klienti_po_1990,

  -- Klienti s více než 5 půjčkami
  (select COUNT(*) from (
      select d.client_id
      from loan l
      join account a on l.account_id = a.account_id
      join disp d on a.account_id = d.account_id
      where d.type = 'OWNER'
      group by d.client_id
      having count(*) > 5
  ) sub) as klienti_vice_nez_5_uveru,

  -- Klienti se zůstatkem > 1000
  (select count(distinct d.client_id)
   from account a
   join disp d ON a.account_id = d.account_id
   join loan
   where d.type = 'OWNER' and amount > 1000) as klienti_balance_nad_1000;


-- karty s končící platností
    -- napiš postup pro obnovení vytvořené tabulky obsahující následující sloupce
        -- client_id, card_id, expiration_date (předpoklad aktivní karty po dobu 3 let od vydání)
        -- client_address (stačí sloupec)

create or replace view expirace_karty as
    select
        c.client_id,
        ca.card_id,
        date_add(ca.issued, interval 3 year) as datum_expirace,
        dis.district_id as adresa
    from card ca
    join disp d on ca.disp_id = d.disp_id
    join client c on d.client_id = c.client_id
    join district dis on c.district_id = dis.district_id
    where ca.issued <= date '1998-12-31';


select * from expirace_karty;


