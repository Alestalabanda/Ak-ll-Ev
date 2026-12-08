function uretVeri()
% URETVERI  30 gunluk akilli ev girdi verisini (girdi.csv) uretir.
%   Kaydedilecek yer : <proje_klasoru>/src/uretVeri.m
%   Calistirma       : MATLAB komut penceresinde  >> uretVeri
%   Cikti            : <proje_klasoru>/data/girdi.csv  (30 gun x 24 saat = 720 satir)
%
%   Sutunlar: Gun, Saat, Hava_Durumu, Gunes_kW, Camasir_kW, Klima_kW,
%             Buzdolabi_kW, TV_kW, Yatak_Lamba_kW, Mutfak_Lamba_kW,
%             Salon_Lamba_kW, Banyo_Laamba_kW, Koridor_Lamba_kW
%
%   Her satir o saatin ortalama gucunu (kW) verir. Adim 1 saat oldugu icin
%   ayni sayi o saatteki enerji (kWh) degeridir.

    rng(42);    % her calistirmada ayni veri cikmasi icin

    %% ===================== AYARLAR (istersen degistir) =====================
    nGun        = 30;           % toplam gun
    nBulutlu    = 20;           % ilk 20 gun Bulutlu, kalani Gunesli
    oranBulutlu = 0.60;         % Bulutlu: gunes uretimi = gunluk tuketimin %60'i
    oranGunesli = [1.25 1.30];  % Gunesli: gunes = tuketimin %125-130'u (%25-30 fazla uretim)

    P.buzdolabi = 0.20;         % kW
    P.camasir   = 2.00;         % kW
    P.tv        = 0.30;         % kW
    P.yatak     = 0.08;         % kW  (5 lambanin toplami ~0.50 kW)
    P.mutfak    = 0.10;         % kW
    P.salon     = 0.20;         % kW
    P.banyo     = 0.06;         % kW
    P.koridor   = 0.06;         % kW

    %% ===================== KLASOR / DOSYA YOLU =====================
    kokKlasor  = kokBul();                           % proje koku (src/ icindeyse bir ust klasor)
    dataKlasor = fullfile(kokKlasor, 'data');
    if ~isfolder(dataKlasor), mkdir(dataKlasor); end
    dosyaYolu  = fullfile(dataKlasor, 'girdi.csv');

    %% ===================== GUNES SEKLI (24 saatlik) =====================
    % 00-06 arasi 0, 06-20 arasi yari-sinus (tepe 12-14 arasi), 20 sonrasi 0
    h = (0:23)';
    t = h + 0.5;                                % saatin ortasi
    gunesSekli = zeros(24,1);
    ic = (t > 6) & (t < 20);
    gunesSekli(ic) = sin(pi * (t(ic) - 6) / 14);

    %% ===================== VERI URETIMI =====================
    N    = nGun * 24;
    Gun  = zeros(N,1);
    Saat = zeros(N,1);
    Hava = strings(N,1);
    V    = zeros(N,10);   % 1 Gunes | 2 Camasir | 3 Klima | 4 Buzdolabi | 5 TV
                          % 6 Yatak | 7 Mutfak  | 8 Salon | 9 Banyo     | 10 Koridor

    for g = 1:nGun
        bulutlu = (g <= nBulutlu);

        % ---- Buzdolabi: 24 saat sabit ----
        buz = P.buzdolabi * ones(24,1);

        % ---- Camasir makinesi: haftada 6 gun, 09:00 veya 10:00'da baslar, 1.5 saat ----
        cam = zeros(24,1);
        if mod(g,7) ~= 0
            bas = 9 + randi([0 1]);             % 9 veya 10
            cam(bas+1) = P.camasir;             % ilk saat tam guc (2.0 kW)
            cam(bas+2) = P.camasir * 0.5;       % yarim saat -> saatlik ortalama 1.0 kW
        end

        % ---- Klima ----
        kl     = zeros(24,1);
        carpan = 0.9 + 0.2 * rand;              % gunluk kucuk degisim
        if bulutlu
            % az saat, dusuk guc
            kl(aralik(h,14,18)) = 0.8 * carpan;
        else
            % ogleden sonra yogun
            kl(aralik(h,12,14)) = 0.8 * carpan;
            kl(aralik(h,14,19)) = 1.6 * carpan;
            kl(aralik(h,19,21)) = 1.0 * carpan;
        end

        % ---- TV: 20:00-23:00 ----
        tv = P.tv * aralik(h,20,23);

        % ---- Lambalar ----
        if bulutlu
            % hava karanlik -> salon ve koridor daha uzun acik
            salon   = aralik(h,7,9)  | aralik(h,15,23);
            koridor = aralik(h,6,9)  | aralik(h,16,23);
        else
            % hava aydinlik -> salon ve koridor kisa sure
            salon   = aralik(h,19,23);
            koridor = aralik(h,19,22);
        end
        yatak  = aralik(h,21,23);
        mutfak = aralik(h,18,21);
        banyo  = aralik(h,7,8) | aralik(h,21,22);

        yatak   = P.yatak   * yatak;
        mutfak  = P.mutfak  * mutfak;
        salon   = P.salon   * salon;
        banyo   = P.banyo   * banyo;
        koridor = P.koridor * koridor;

        % ---- Gunluk toplam tuketim (gunes haric) ----
        tuketim  = cam + kl + buz + tv + yatak + mutfak + salon + banyo + koridor;
        gunlukTk = sum(tuketim);                % kWh

        % ---- Gunes uretimi: gunluk toplam hedef orana gore olceklenir ----
        if bulutlu
            hedefOran = oranBulutlu;
            gurultu   = 0.85 + 0.15 * rand(24,1);   % bulut dalgalanmasi
            hava      = "Bulutlu";
        else
            hedefOran = oranGunesli(1) + diff(oranGunesli) * rand;
            gurultu   = 0.95 + 0.05 * rand(24,1);   % az dalgalanma
            hava      = "Gunesli";
        end
        sekil = gunesSekli .* gurultu;
        gunes = sekil / sum(sekil) * hedefOran * gunlukTk;

        % ---- Matrise yaz ----
        idx = (g-1)*24 + (1:24);
        Gun(idx)  = g;
        Saat(idx) = h;
        Hava(idx) = hava;
        V(idx,:)  = [gunes, cam, kl, buz, tv, yatak, mutfak, salon, banyo, koridor];
    end

    V = round(V, 3);

    %% ===================== TABLO + CSV =====================
    adlar = {'Gunes_kW','Camasir_kW','Klima_kW','Buzdolabi_kW','TV_kW', ...
             'Yatak_Lamba_kW','Mutfak_Lamba_kW','Salon_Lamba_kW', ...
             'Banyo_Lamba_kW','Koridor_Lamba_kW'};
    T = [table(Gun, Saat, Hava, 'VariableNames', {'Gun','Saat','Hava_Durumu'}), ...
         array2table(V, 'VariableNames', adlar)];

    assert(height(T) == N, 'Satir sayisi beklenen degil!');
    writetable(T, dosyaYolu);
    fprintf('Yazildi: %s  (%d satir)\n', dosyaYolu, height(T));

    %% ===================== KONTROL OZETI =====================
    gunesGun = sum(reshape(V(:,1), 24, nGun), 1)';          % kWh/gun
    tukGun   = sum(reshape(sum(V(:,2:10), 2), 24, nGun), 1)';
    b = 1:nBulutlu;
    s = nBulutlu+1:nGun;

    fprintf('\n--- OZET (gunluk ortalama, kWh) ---\n');
    fprintf('Bulutlu (%2d gun): tuketim %5.1f | gunes %5.1f | gunes/tuketim = %%%.0f\n', ...
        numel(b), mean(tukGun(b)), mean(gunesGun(b)), 100*mean(gunesGun(b)./tukGun(b)));
    fprintf('Gunesli (%2d gun): tuketim %5.1f | gunes %5.1f | gunes/tuketim = %%%.0f\n', ...
        numel(s), mean(tukGun(s)), mean(gunesGun(s)), 100*mean(gunesGun(s)./tukGun(s)));
    fprintf('Sebekiye satilan (Gunesli gunlerde gunluk ortalama fazla uretim): %.1f kWh\n', ...
        mean(gunesGun(s) - tukGun(s)));
    fprintf('Gunes tepe gucu: %.2f kW\n', max(V(:,1)));
end

function m = aralik(h, bas, bit)
% 24x1 mantiksal vektor: bas <= saat < bit ise 1
    m = (h >= bas) & (h < bit);
end
