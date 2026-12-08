function uretAylik()
% uretAylik.m -> data/aylik_girdi.csv dosyasini uretir (30 gun x 24 saat = 720 satir)
%
% Temel gun profili data/girdi.csv dosyasindan okunur (uretVeri.m uretir).
% Uzerine su degisiklikler yapilir:
%   * Hafta sonu (6,7,13,14,20,21,27,28. gunler): daha cok TV, ek camasir, uzun aydinlatma
%   * Hava durumu: gunesli / parcali bulutlu / bulutlu / yagmurlu (yagmurlu = gunes uretimi 0)
% 1. gun Pazartesi kabul edilir. Rastgelelik sabit tohumludur: her calistirmada ayni veri cikar.

kok = fileparts(mfilename('fullpath'));
if ~isfile(fullfile(kok, 'data', 'girdi.csv')), uretVeri(); end
B = readtable(fullfile(kok, 'data', 'girdi.csv'));   % 24 satirlik temel gun

% Hava kodu (30 gun): 1 gunesli, 2 parcali bulutlu, 3 bulutlu, 4 yagmurlu
havaKod   = [1 1 2 1 1 3 2 1 1 2 4 4 3 1 1 1 2 1 3 1 1 4 4 2 1 1 3 1 2 1];
havaCarpan = [1.0 0.7 0.4 0.0];                       % kod -> gunes carpani
havaAd     = {'Gunesli','Parcali bulutlu','Bulutlu','Yagmurlu'};

rng(42);                                              % tekrarlanabilir
nGun = 30;
Gun = zeros(nGun*24,1);  Saat = Gun;
Gunes = Gun; Buzdolabi = Gun; Camasir = Gun; Aydinlatma = Gun; TV = Gun;
GunTipi = cell(nGun*24,1);  Hava = cell(nGun*24,1);

for g = 1:nGun
    hs = any(mod(g,7) == [6 0]);                      % 6. ve 7. gunler = hafta sonu

    gunes = B.Gunes_kW;  buz = B.Buzdolabi_kW;
    cam   = B.Camasir_kW; ayd = B.Aydinlatma_kW; tv = B.TV_kW;

    if hs
        tv(15:23)  = max(tv(15:23), 0.3);             % 14:00-22:00 arasi TV acik
        cam(16)    = 2.0;  cam(17) = 1.0;             % 15:00-16:30 ikinci camasir
        ayd(18:23) = 0.5;                             % 17:00-23:00 aydinlatma
    end

    % Gunes: hava carpani + kucuk rastgele dalgalanma (yagmurda tam 0)
    k = havaCarpan(havaKod(g));
    if k > 0
        gunes = gunes * k .* (1 + 0.05*randn(24,1));
        gunes = max(gunes, 0);
    else
        gunes = zeros(24,1);
    end

    r = (g-1)*24 + (1:24);
    Gun(r) = g;  Saat(r) = 0:23;
    Gunes(r) = round(gunes,3); Buzdolabi(r) = buz; Camasir(r) = cam;
    Aydinlatma(r) = ayd; TV(r) = tv;
    if hs, GunTipi(r) = {'Hafta sonu'}; else, GunTipi(r) = {'Hafta ici'}; end
    Hava(r) = havaAd(havaKod(g));
end

T = table(Gun, Saat, GunTipi, Hava, Gunes, Buzdolabi, Camasir, Aydinlatma, TV, ...
    'VariableNames', {'Gun','Saat','GunTipi','Hava','Gunes_kW','Buzdolabi_kW', ...
                      'Camasir_kW','Aydinlatma_kW','TV_kW'});

if ~isfolder(fullfile(kok,'data')), mkdir(fullfile(kok,'data')); end
writetable(T, fullfile(kok, 'data', 'aylik_girdi.csv'));
disp('data/aylik_girdi.csv olusturuldu (720 satir).');
end
