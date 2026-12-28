-- Genç Nesil Spor Kulübü veritabanı. Supabase > SQL Editor'da bir kez çalıştırın.
create table public.ilceler (id bigint generated always as identity primary key, ad text not null, sira int default 999);

create table public.birimler (
  id bigint generated always as identity primary key,
  ad text not null unique, kategori text not null, aciklama text default '',
  sira int default 999, ilce_id bigint references public.ilceler);

create table public.profiller (
  id uuid primary key references auth.users on delete cascade,
  ad text default '', soyad text default '', telefon text default '', email text default '',
  unvan text, bagli_birim text, yetki_seviyesi text not null default 'Üye',
  ilce_id bigint references public.ilceler, birim_id bigint references public.birimler,
  talep_edilen_birim_id bigint references public.birimler,
  onay_durumu text not null default 'bekliyor', ilce_yoneticisi boolean not null default false,
  onesignal_id text, created_at timestamptz default now());

create table public.faaliyetler (
  id bigint generated always as identity primary key,
  baslik text not null, tarih text, baslangic_tarihi date, bitis_tarihi date,
  durum text default 'Yapılacak', oncelik text default 'Normal', kategori text default 'Genel',
  atanan_kisi_id uuid references public.profiller on delete set null, sorumlu_kisi_ad text,
  hedef_birim_id bigint references public.birimler, hedef_birim text,
  sorumlu_birim_id bigint references public.birimler, olusturan_unvan text,
  ilce_id bigint references public.ilceler, atayan_ad text,
  onay_durumu text not null default 'Onaylandı',
  konum_adi text, konum_adres text,
  misafirler jsonb default '[]', katilimcilar jsonb default '[]',
  bagli_faaliyet_id bigint references public.faaliyetler on delete cascade, bagli_faaliyet_baslik text,
  created_at timestamptz default now());

create table public.faaliyet_butce_kalemleri (
  id bigint generated always as identity primary key,
  faaliyet_id bigint not null references public.faaliyetler on delete cascade,
  kalem text not null, adet int default 1, tahmini_tutar numeric default 0,
  gerceklesen_tutar numeric default 0, alindi boolean default false,
  created_at timestamptz default now());

create table public.toplanti_notlari (
  id bigint generated always as identity primary key,
  tur text not null default 'Haftalık Toplantı', tarih text, konu text, notlar text,
  katilanlar text default '', olusturan_birim text default '', created_at timestamptz default now());

create table public.ogrenciler (
  id bigint generated always as identity primary key,
  brans text not null check (brans in ('okculuk','izcilik')),
  ad text not null, soyad text default '', dogum_tarihi date,
  veli_ad text default '', veli_telefon text default '', grup text default '',
  seviye text default '', notlar text default '', aktif boolean not null default true,
  created_at timestamptz default now());

create table public.dersler (
  id bigint generated always as identity primary key,
  brans text not null check (brans in ('okculuk','izcilik')),
  tarih date not null, konu text not null, grup text default '', egitmen text default '',
  created_at timestamptz default now());

create table public.yoklama (
  ders_id bigint references public.dersler on delete cascade,
  ogrenci_id bigint references public.ogrenciler on delete cascade,
  geldi boolean not null default false, primary key (ders_id, ogrenci_id));

-- Yetki yardımcıları
create function public.ben_admin() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from profiller where id = auth.uid()
    and (yetki_seviyesi = 'Admin' or unvan in ('Kulüp Başkanı','Başkan Yardımcısı','Genel Sekreter'))) $$;
create function public.ben_egitmen() returns boolean language sql stable security definer set search_path = public as $$
  select ben_admin() or exists(select 1 from profiller where id = auth.uid()
    and onay_durumu = 'onaylandı' and yetki_seviyesi = 'Eğitmen') $$;
create function public.ben_onayli() returns boolean language sql stable security definer set search_path = public as $$
  select ben_admin() or exists(select 1 from profiller where id = auth.uid() and onay_durumu = 'onaylandı') $$;
create function public.benim_birim_id() returns bigint language sql stable security definer set search_path = public as $$
  select birim_id from profiller where id = auth.uid() $$;
create function public.benim_birim_adim() returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(p.unvan,''), nullif(p.bagli_birim,''), b.ad, '')
  from profiller p left join birimler b on b.id = p.birim_id where p.id = auth.uid() $$;

-- Kullanıcı kendi yetkisini yükseltemesin
create function public.profil_koru() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or ben_admin() then return new; end if;
  if tg_op = 'INSERT' then
    new.yetki_seviyesi := 'Üye'; new.onay_durumu := 'bekliyor';
    new.unvan := null; new.bagli_birim := null; new.birim_id := null; new.ilce_yoneticisi := false;
  else
    new.id := old.id; new.yetki_seviyesi := old.yetki_seviyesi; new.onay_durumu := old.onay_durumu;
    new.unvan := old.unvan; new.bagli_birim := old.bagli_birim; new.birim_id := old.birim_id;
    new.ilce_yoneticisi := old.ilce_yoneticisi;
  end if;
  return new;
end $$;
create trigger profil_koru before insert or update on public.profiller for each row execute function public.profil_koru();

create function public.yeni_uye() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiller (id, ad, soyad, telefon, email, talep_edilen_birim_id)
  values (new.id, coalesce(new.raw_user_meta_data->>'ad',''), coalesce(new.raw_user_meta_data->>'soyad',''),
    coalesce(new.raw_user_meta_data->>'telefon',''), new.email,
    (new.raw_user_meta_data->>'talep_edilen_birim_id')::bigint)
  on conflict (id) do nothing;
  return new;
end $$;
create trigger yeni_uye after insert on auth.users for each row execute function public.yeni_uye();

-- Yönetici olmayanın eklediği/düzenlediği faaliyet onay bekler
create function public.faaliyet_koru() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or ben_admin() then return new; end if;
  if tg_op = 'INSERT' then new.onay_durumu := 'Bekliyor';
  else
    if new.onay_durumu <> 'Bekliyor' then new.onay_durumu := old.onay_durumu; end if;
    -- Yalnızca görevli olan kişi durumdan başka bir şeyi değiştiremez
    if not (ben_egitmen() and old.sorumlu_birim_id = benim_birim_id())
       and (to_jsonb(new) - 'durum') <> (to_jsonb(old) - 'durum') then
      raise exception 'yetki yok';
    end if;
  end if;
  return new;
end $$;
create trigger faaliyet_koru before insert or update on public.faaliyetler for each row execute function public.faaliyet_koru();

alter table public.ilceler enable row level security;
alter table public.birimler enable row level security;
alter table public.profiller enable row level security;
alter table public.faaliyetler enable row level security;
alter table public.faaliyet_butce_kalemleri enable row level security;
alter table public.toplanti_notlari enable row level security;
alter table public.ogrenciler enable row level security;
alter table public.dersler enable row level security;
alter table public.yoklama enable row level security;

create policy oku on public.ilceler for select using (true);
create policy oku on public.birimler for select using (true);
create policy yonet on public.birimler for all using (ben_admin()) with check (ben_admin());

create policy oku on public.profiller for select using (id = auth.uid() or ben_egitmen());
create policy ekle on public.profiller for insert with check (id = auth.uid() or ben_admin());
create policy guncelle on public.profiller for update using (id = auth.uid() or ben_admin()) with check (id = auth.uid() or ben_admin());
create policy sil on public.profiller for delete using (ben_admin());

create policy oku on public.faaliyetler for select using (ben_onayli());
create policy ekle on public.faaliyetler for insert with check (ben_egitmen());
create policy guncelle on public.faaliyetler for update using (
  ben_admin() or (ben_egitmen() and sorumlu_birim_id = benim_birim_id()) or atanan_kisi_id = auth.uid())
  with check (ben_onayli());
create policy sil on public.faaliyetler for delete using (
  ben_admin() or (ben_egitmen() and sorumlu_birim_id = benim_birim_id()));

create policy yonet on public.faaliyet_butce_kalemleri for all using (ben_egitmen()) with check (ben_egitmen());
create policy yonet on public.toplanti_notlari for all
  using (ben_admin() or (ben_egitmen() and olusturan_birim = benim_birim_adim()))
  with check (ben_admin() or (ben_egitmen() and olusturan_birim = benim_birim_adim()));
-- Çocuk ve veli bilgileri yalnızca yönetim ve eğitmenlere açık
create policy yonet on public.ogrenciler for all using (ben_egitmen()) with check (ben_egitmen());
create policy yonet on public.dersler for all using (ben_egitmen()) with check (ben_egitmen());
create policy yonet on public.yoklama for all using (ben_egitmen()) with check (ben_egitmen());

-- Uygulamanın tablolara erişim izni (satır kuralları yukarıda)
grant usage on schema public to anon, authenticated;
grant select on public.birimler, public.ilceler to anon;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;

alter publication supabase_realtime add table public.faaliyetler, public.profiller, public.birimler, public.faaliyet_butce_kalemleri;

insert into public.birimler (ad, kategori, sira) values
  ('Yönetim Kurulu','Yönetim',1),
  ('Eğitim Komisyonu','Komisyon',10), ('Organizasyon Komisyonu','Komisyon',11), ('Tanıtım Komisyonu','Komisyon',12),
  ('Okçuluk','Branş',20), ('İzcilik','Branş',21), ('Genel Etkinlik','Branş',22);

-- İLK YÖNETİCİ: uygulamadan kayıt olduktan sonra e-postanızı yazıp ayrıca çalıştırın:
-- update public.profiller set yetki_seviyesi='Admin', onay_durumu='onaylandı' where email='ornek@eposta.com';
