function calistirSim()
% calistirSim.m -> data/girdi.csv'yi okur, Simulink'ten gecirir, results/ altina yazar
%
%  Girdi : data/girdi.csv  (uretVeri.m uretir; 30 gun x 24 saat = 720 satir)
%  Cikti : results/aylik_saatlik.csv  (720 satir, saat saat sonuc)
%          results/aylik.csv          (30 satir, gun gun ozet + maliyet)

TARIFE = 3;   % TL / kWh (sebekeden cekilen enerji icin ornek tarife)

kok = kokBul();
addpath(kok);
if ~isfolder(fullfile(kok,'results')), mkdir(fullfile(kok,'results')); end
if ~isfile(fullfile(kok,'data','girdi.csv')), uretVeri(); end
if ~isfile(fullfile(kok,'akilliEv.slx')),     olusturModel(); end

% Girdi sutunlari: once Gunes, sonra 9 cihaz (K matrisi bu sirayi bekler)
cols = {'Gunes_kW','Camasir_kW','Klima_kW','Buzdolabi_kW','TV_kW', ...
        'Yatak_Lamba_kW','Mutfak_Lamba_kW','Salon_Lamba_kW', ...
        'Banyo_Lamba_kW','Koridor_Lamba_kW'};

T = readtable(fullfile(kok,'data','girdi.csv'));
eksik = setdiff([{'Gun','Saat','Hava_Durumu'}, cols], T.Properties.VariableNames);
if ~isempty(eksik)
    error('girdi.csv icinde su sutunlar yok: %s (uretVeri calistirin)', strjoin(eksik, ', '));
end
N = height(T);
if N ~= 720
    error('girdi.csv 720 satir (30 gun x 24 saat) olmali, bulunan: %d', N);
end

% ---------------- Simulink ----------------
X = T{:, cols};                                % 720 x 10
nCol = numel(cols);
K = [eye(nCol); 0 ones(1, nCol-1)];            % ilk 10 cikti aynen, 11. cikti = cihazlarin toplami
in = Simulink.SimulationInput('akilliEv');
in = setVariable(in, 'girdi', timeseries(X, (0:N-1)'));
in = setVariable(in, 'K', K);
in = setModelParameter(in, 'StopTime', num2str(N-1));
out = sim(in);
V = squeeze(out.cikti.Data);
if size(V,1) ~= N, V = V'; end
if ~isequal(size(V), [N nCol+1])
    error('Simulink ciktisi beklenen boyutta degil: %s', mat2str(size(V)));
end

gunes = V(:,1);  tuk = V(:,end);
Sebekeden_kW = max(tuk - gunes, 0);
Fazla_kW     = max(gunes - tuk, 0);

M = [T(:, {'Gun','Saat','Hava_Durumu'}), ...
     array2table([V Sebekeden_kW Fazla_kW], 'VariableNames', ...
        [cols, {'Toplam_Tuketim_kW','Sebekeden_kW','Fazla_kW'}])];
writetable(M, fullfile(kok,'results','aylik_saatlik.csv'));
disp('results/aylik_saatlik.csv olusturuldu.');

% ---------------- Gun gun ozet ----------------
nGun = max(T.Gun);
Gun = (1:nGun)';
Hava_Durumu = cell(nGun,1);
Uretim = zeros(nGun,1); Tuketim = Uretim; Sebeke = Uretim; Fazla = Uretim; Karsilanan = Uretim;
for g = 1:nGun
    r = M.Gun == g;
    Hava_Durumu{g} = char(string(M.Hava_Durumu(find(r,1))));
    Uretim(g)  = sum(M.Gunes_kW(r));
    Tuketim(g) = sum(M.Toplam_Tuketim_kW(r));
    Sebeke(g)  = sum(M.Sebekeden_kW(r));
    Fazla(g)   = sum(M.Fazla_kW(r));
    Karsilanan(g) = 100 * sum(min(M.Gunes_kW(r), M.Toplam_Tuketim_kW(r))) / Tuketim(g);
end
Net     = Tuketim - Uretim;          % + : net cekilen, - : net fazla
Maliyet = Sebeke * TARIFE;           % sadece sebekeden cekilen odenir
O = table(Gun, Hava_Durumu, Uretim, Tuketim, Sebeke, Fazla, Net, Maliyet, Karsilanan, ...
    'VariableNames', {'Gun','Hava_Durumu','Uretim_kWh','Tuketim_kWh', ...
    'Sebekeden_kWh','Fazla_kWh','Net_kWh','Maliyet_TL','Karsilanan_Yuzde'});
writetable(O, fullfile(kok,'results','aylik.csv'));
disp('results/aylik.csv olusturuldu.');

fprintf('\n--- AYLIK OZET ---\n');
fprintf('Toplam uretim    : %.1f kWh\n', sum(Uretim));
fprintf('Toplam tuketim   : %.1f kWh\n', sum(Tuketim));
fprintf('Sebekeden cekilen: %.1f kWh  -> %.2f TL\n', sum(Sebeke), sum(Maliyet));
fprintf('Sebekeye verilen fazla: %.1f kWh\n', sum(Fazla));
end
