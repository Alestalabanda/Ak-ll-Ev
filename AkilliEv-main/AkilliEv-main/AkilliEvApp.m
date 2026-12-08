classdef AkilliEvApp < handle
    % AkilliEvApp  Akilli Ev Enerji Izleme arayuzu (gunluk + aylik)
    %
    %   Calistirmak icin:   AkilliEvApp
    %   Veriler results/ klasorunden okunur (calistirSim.m uretir, o da
    %   data/girdi.csv'yi kullanir - uretVeri.m uretir). Dosyalar yoksa
    %   uygulama gerekli adimlari kendisi calistirir.

    properties (Constant)
        TARIFE = 3;                            % TL/kWh (calistirSim.m ile ayni)
        % Cihaz sutunlari (uretVeri.m ile ayni sira) ve gosterim adlari
        CIHAZ_KOL = {'Camasir_kW','Klima_kW','Buzdolabi_kW','TV_kW', ...
                     'Yatak_Lamba_kW','Mutfak_Lamba_kW','Salon_Lamba_kW', ...
                     'Banyo_Lamba_kW','Koridor_Lamba_kW'};
        CIHAZ_AD  = {'Çamaşır makinesi','Klima','Buzdolabı','TV', ...
                     'Yatak odası lambası','Mutfak lambası','Salon lambası', ...
                     'Banyo lambası','Koridor lambası'};
        CIHAZ_KISA = {'Çamaşır','Klima','Buzdolabı','TV', ...
                      'Yatak L.','Mutfak L.','Salon L.','Banyo L.','Koridor L.'};
        RENK_GUNES  = [0.95 0.60 0.10];
        RENK_TUK    = [0.15 0.40 0.80];
        RENK_GRI    = [0.55 0.60 0.68];
        RENK_YESIL  = [0.00 0.55 0.20];
        RENK_KIRMIZI= [0.80 0.10 0.10];
    end

    properties
        UIFigure
        TabGroup
        GunlukTab
        AylikTab
        % --- gunluk sekme ---
        GunDropDown
        SpeedDropDown
        StartButton
        YenileButton
        DayLabel
        TimeLabel
        SolarLabel
        UsageLabel
        NetLabel
        CostLabel
        UIAxesCizgi
        UIAxesCihaz
        LineGunes
        LineTuk
        CihazBar
        DeviceTable
        % --- aylik sekme ---
        MonthLabel
        AylikAxes1
        AylikAxes2
        AylikAxes3
        AylikTable
        % --- veri / durum ---
        Kok
        Saatlik        % results/aylik_saatlik.csv (720 satir)
        Ozet           % results/aylik.csv (30 satir)
        Aktif double = 1        % secili gun (1..30)
        KosuNo double = 0
        Calisiyor logical = false
    end

    methods
        function app = AkilliEvApp
            app.Kok = kokBul();
            addpath(app.Kok);
            app.verileriYukle();
            app.arayuzuKur();
            app.gunuCiz(app.Aktif, 24);
            app.aylikCiz();
            if nargout == 0
                clear app
            end
        end

        function delete(app)
            app.Calisiyor = false;
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end

        % ---------------- Baslat / Durdur ----------------
        function baslatDurdur(app)
            if app.Calisiyor
                app.Calisiyor = false;
                app.StartButton.Text = 'Başlat';
                return
            end
            app.KosuNo = app.KosuNo + 1;
            id = app.KosuNo;
            app.Calisiyor = true;
            app.StartButton.Text = 'Durdur';
            d = app.Aktif;
            n = height(app.gunVerisi(d));
            try
                for k = 1:n
                    if ~app.kosuSuruyor(id), break; end
                    app.gunuCiz(d, k);
                    t0 = tic;
                    % 1x = her simule saat 2 sn. Hiz bekleme sirasinda da okunur,
                    % boylece dropdown calisirken degistirilebilir.
                    while app.kosuSuruyor(id) && toc(t0) < 2 / app.hiz()
                        pause(0.02);
                    end
                end
            catch ME
                if app.arayuzAcik(), rethrow(ME); end
            end
            if app.arayuzAcik() && id == app.KosuNo
                app.Calisiyor = false;
                app.StartButton.Text = 'Başlat';
            end
        end

        function gunDegisti(app)
            app.durdur();
            app.Aktif = app.GunDropDown.Value;
            app.gunuCiz(app.Aktif, height(app.gunVerisi(app.Aktif)));
        end

        function yenile(app)
            % CSV'ler degistiyse (calistirSim tekrar calistiysa) verileri yeniden okur
            app.durdur();
            secili = app.Aktif;
            app.verileriYukle();
            app.gunDropDownDoldur();
            app.Aktif = secili;
            app.GunDropDown.Value = secili;
            app.gunuCiz(app.Aktif, height(app.gunVerisi(app.Aktif)));
            app.aylikCiz();
        end

        function durdur(app)
            app.Calisiyor = false;
            app.StartButton.Text = 'Başlat';
        end

        function tabloSecildi(app, ev)
            if isempty(ev.Indices), return; end
            g = ev.Indices(1);
            app.GunDropDown.Value = g;
            app.gunDegisti();
            app.TabGroup.SelectedTab = app.GunlukTab;
        end

        function kapat(app)
            delete(app);
        end
    end

    methods (Access = private)
        function tf = arayuzAcik(app)
            tf = isvalid(app) && ~isempty(app.UIFigure) && isvalid(app.UIFigure);
        end

        function tf = kosuSuruyor(app, id)
            tf = app.arayuzAcik() && app.Calisiyor && id == app.KosuNo;
        end

        function h = hiz(app)
            h = str2double(erase(app.SpeedDropDown.Value, 'x'));
        end

        % ---------------- Veri ----------------
        function verileriYukle(app)
            rd = fullfile(app.Kok, 'results');
            dosyalar = {'aylik_saatlik.csv','aylik.csv'};
            for deneme = 1:2
                eksik = ~all(cellfun(@(x) isfile(fullfile(rd,x)), dosyalar));
                if ~eksik
                    app.Saatlik = readtable(fullfile(rd,'aylik_saatlik.csv'));
                    app.Ozet    = readtable(fullfile(rd,'aylik.csv'));
                    gerekli = [{'Gun','Saat','Hava_Durumu','Gunes_kW','Toplam_Tuketim_kW', ...
                                'Sebekeden_kW','Fazla_kW'}, app.CIHAZ_KOL];
                    if all(ismember(gerekli, app.Saatlik.Properties.VariableNames)) && ...
                            height(app.Saatlik) == 720 && height(app.Ozet) == 30
                        return
                    end
                end
                if deneme == 1
                    calistirSim();      % dosyalar yok/eski formatta -> uret
                end
            end
            error('AkilliEv:veri', ...
                'results/ klasorundeki CSV dosyalari okunamadi. uretVeri ve calistirSim komutlarini calistirin.');
        end

        function V = gunVerisi(app, d)
            V = app.Saatlik(app.Saatlik.Gun == d, :);
        end

        function s = trHava(~, h)
            switch char(string(h))
                case 'Gunesli',  s = 'Güneşli';
                case 'Bulutlu',  s = 'Bulutlu';
                otherwise,       s = char(string(h));
            end
        end

        % ---------------- Arayuz ----------------
        function arayuzuKur(app)
            app.UIFigure = uifigure('Name','Akıllı Ev Enerji İzleme', ...
                'Position',[40 40 1240 760], ...
                'CloseRequestFcn', @(~,~) app.kapat());
            root = uigridlayout(app.UIFigure, [2 1]);
            root.RowHeight = {44, '1x'};
            root.Padding = [10 8 10 10];

            uilabel(root, 'Text','Akıllı Ev Enerji İzleme', ...
                'FontSize',24, 'FontWeight','bold');
            app.TabGroup = uitabgroup(root);
            app.GunlukTab = uitab(app.TabGroup, 'Title','Günlük');
            app.AylikTab  = uitab(app.TabGroup, 'Title','Aylık (30 gün)');

            app.gunlukSekmeKur();
            app.aylikSekmeKur();
        end

        function gunlukSekmeKur(app)
            g = uigridlayout(app.GunlukTab, [3 2]);
            g.RowHeight = {44, 130, '1x'};
            g.ColumnWidth = {'2x','1x'};

            % --- kontroller ---
            c = uigridlayout(g, [1 7]);
            c.Layout.Row = 1; c.Layout.Column = [1 2];
            c.ColumnWidth = {40, 220, 30, 90, 110, 140, '1x'};
            c.Padding = [0 4 0 4];
            uilabel(c, 'Text','Gün:', 'HorizontalAlignment','right');
            app.GunDropDown = uidropdown(c, ...
                'ValueChangedFcn', @(~,~) app.gunDegisti());
            app.gunDropDownDoldur();
            uilabel(c, 'Text','Hız:', 'HorizontalAlignment','right');
            app.SpeedDropDown = uidropdown(c, ...
                'Items', {'1x','2x','4x','8x','16x'}, 'Value','1x');
            app.StartButton = uibutton(c, 'push', 'Text','Başlat', ...
                'FontWeight','bold', ...
                'ButtonPushedFcn', @(~,~) app.baslatDurdur());
            app.YenileButton = uibutton(c, 'push', 'Text','Verileri Yenile', ...
                'ButtonPushedFcn', @(~,~) app.yenile());

            % --- bilgi etiketleri ---
            p = uipanel(g, 'Title','Anlık Durum');
            p.Layout.Row = 2; p.Layout.Column = [1 2];
            pg = uigridlayout(p, [3 2]);
            pg.RowHeight = {28, 24, 24};
            pg.ColumnWidth = {'1x','1x'};
            app.DayLabel   = uilabel(pg, 'FontWeight','bold', 'FontSize',14);
            app.TimeLabel  = uilabel(pg, 'FontWeight','bold', 'FontSize',20);
            app.SolarLabel = uilabel(pg);
            app.UsageLabel = uilabel(pg);
            app.NetLabel   = uilabel(pg, 'FontWeight','bold');
            app.CostLabel  = uilabel(pg);

            % --- grafikler ---
            gl = uigridlayout(g, [2 1]);
            gl.Layout.Row = 3; gl.Layout.Column = 1;
            gl.Padding = [0 0 0 0];
            app.UIAxesCizgi = uiaxes(gl);
            title(app.UIAxesCizgi, 'Güneş Üretimi ve Toplam Tüketim (kW)');
            xlabel(app.UIAxesCizgi, 'Saat'); ylabel(app.UIAxesCizgi, 'kW');
            grid(app.UIAxesCizgi, 'on');
            hold(app.UIAxesCizgi, 'on');
            app.LineGunes = plot(app.UIAxesCizgi, NaN, NaN, '-o', 'Color', app.RENK_GUNES, ...
                'LineWidth', 2, 'MarkerSize', 4, 'DisplayName', 'Güneş üretimi');
            app.LineTuk = plot(app.UIAxesCizgi, NaN, NaN, '-o', 'Color', app.RENK_TUK, ...
                'LineWidth', 2, 'MarkerSize', 4, 'DisplayName', 'Toplam tüketim');
            hold(app.UIAxesCizgi, 'off');
            xlim(app.UIAxesCizgi, [0 23]);
            legend(app.UIAxesCizgi, 'Location', 'northwest');

            app.UIAxesCihaz = uiaxes(gl);
            title(app.UIAxesCihaz, 'Anlık Cihaz Tüketimi (kW)');
            ylabel(app.UIAxesCihaz, 'kW');
            nC = numel(app.CIHAZ_KOL);
            app.CihazBar = bar(app.UIAxesCihaz, 1:nC, zeros(1,nC), 'FaceColor', app.RENK_TUK);
            app.UIAxesCihaz.XTick = 1:nC;
            app.UIAxesCihaz.XTickLabel = app.CIHAZ_KISA;

            % --- cihaz tablosu ---
            app.DeviceTable = uitable(g, ...
                'ColumnName', {'Kalem','Şu an (kW)','Bugüne kadar (kWh)'}, ...
                'RowName', {}, 'ColumnWidth', {'auto','auto','auto'});
            app.DeviceTable.Layout.Row = 3; app.DeviceTable.Layout.Column = 2;
        end

        function aylikSekmeKur(app)
            g = uigridlayout(app.AylikTab, [3 1]);
            g.RowHeight = {70, '1x', '1x'};

            p = uipanel(g, 'Title','Aylık Özet (30 gün)');
            pg = uigridlayout(p, [1 1]);
            pg.Padding = [8 4 8 4];
            app.MonthLabel = uilabel(pg, 'FontSize',14, 'WordWrap','on', ...
                'FontWeight','bold');

            gl = uigridlayout(g, [1 3]);
            gl.Padding = [0 0 0 0];
            gl.ColumnWidth = {'1.3x','1x','1x'};
            app.AylikAxes1 = uiaxes(gl);
            app.AylikAxes2 = uiaxes(gl);
            app.AylikAxes3 = uiaxes(gl);

            app.AylikTable = uitable(g, 'RowName', {}, ...
                'ColumnSortable', false, ...
                'CellSelectionCallback', @(~,ev) app.tabloSecildi(ev));
        end

        function gunDropDownDoldur(app)
            O = app.Ozet;
            items = cell(1, 30);
            for g = 1:30
                items{g} = sprintf('Gün %d - %s', g, app.trHava(O.Hava_Durumu(g)));
            end
            app.GunDropDown.Items = items;
            app.GunDropDown.ItemsData = 1:30;
            app.GunDropDown.Value = 1;
            app.Aktif = 1;
        end

        % ---------------- Cizim ----------------
        function sinirAyarla(~, ax, lim)
            % Y siniri sadece degistiyse atanir (her karede atamak animasyonu yavaslatir)
            if ~isequal(ax.YLim, lim), ax.YLim = lim; end
        end

        function gunuCiz(app, d, k)
            V = app.gunVerisi(d);
            s     = V.Saat;
            gunes = V.Gunes_kW;
            tuk   = V.Toplam_Tuketim_kW;
            seb   = V.Sebekeden_kW;
            faz   = V.Fazla_kW;
            cGunes = sum(gunes(1:k));  cTuk = sum(tuk(1:k));
            cSeb   = sum(seb(1:k));    cFaz = sum(faz(1:k));
            if cTuk > 0
                karsilanan = 100 * sum(min(gunes(1:k), tuk(1:k))) / cTuk;
            else
                karsilanan = 0;
            end

            % --- etiketler ---
            app.DayLabel.Text = sprintf('Gün %d - %s', d, app.trHava(V.Hava_Durumu(1)));
            app.TimeLabel.Text  = sprintf('Saat: %02d:00', s(k));
            app.SolarLabel.Text = sprintf('Güneş üretimi: %.2f kW  (bugüne kadar %.2f kWh)', ...
                gunes(k), cGunes);
            app.UsageLabel.Text = sprintf('Toplam tüketim: %.2f kW  (bugüne kadar %.2f kWh)', ...
                tuk(k), cTuk);
            if seb(k) > 0
                app.NetLabel.Text = sprintf('Şebekeden çekilen: %.2f kW', seb(k));
                app.NetLabel.FontColor = app.RENK_KIRMIZI;
            else
                app.NetLabel.Text = sprintf('Şebekeye verilen fazla: %.2f kW', faz(k));
                app.NetLabel.FontColor = app.RENK_YESIL;
            end
            app.CostLabel.Text = sprintf( ...
                'Bugüne kadar: şebekeden %.2f kWh | fazla %.2f kWh | maliyet %.2f TL | güneşten karşılanan %%%.0f', ...
                cSeb, cFaz, cSeb * app.TARIFE, karsilanan);

            % --- cizgi grafik (nesneler arayuzuKur'da olusturulur, burada veri guncellenir) ---
            set(app.LineGunes, 'XData', s(1:k), 'YData', gunes(1:k));
            set(app.LineTuk,   'XData', s(1:k), 'YData', tuk(1:k));
            app.sinirAyarla(app.UIAxesCizgi, [0 max(1, 1.15 * max([gunes; tuk]))]);

            % --- cihaz cubuk grafigi ---
            cihaz = V{:, app.CIHAZ_KOL};                 % 24 x 9
            app.CihazBar.YData = cihaz(k,:);
            app.sinirAyarla(app.UIAxesCihaz, [0 max(0.5, 1.15 * max(cihaz(:)))]);

            % --- tablo ---
            kalem  = [{'Güneş (üretim)'}, app.CIHAZ_AD, {'Toplam tüketim'}];
            anlik  = [gunes(k), cihaz(k,:), tuk(k)];
            toplam = [cGunes, sum(cihaz(1:k,:), 1), cTuk];
            nR = numel(kalem);
            data = cell(nR, 3);
            for i = 1:nR
                data{i,1} = kalem{i};
                data{i,2} = sprintf('%.2f', anlik(i));
                data{i,3} = sprintf('%.2f', toplam(i));
            end
            app.DeviceTable.Data = data;
            drawnow limitrate
        end

        function aylikCiz(app)
            O = app.Ozet;  H = app.Saatlik;
            bulutlu = strcmp(string(O.Hava_Durumu), "Bulutlu");
            karsilanan = 100 * sum(min(H.Gunes_kW, H.Toplam_Tuketim_kW)) / sum(H.Toplam_Tuketim_kW);
            app.MonthLabel.Text = sprintf([ ...
                'Üretim: %.1f kWh   |   Tüketim: %.1f kWh   |   Şebekeden çekilen: %.1f kWh   |   ' ...
                'Şebekeye verilen: %.1f kWh   |   Aylık maliyet: %.2f TL   |   ' ...
                'Güneşten karşılanan: %%%.0f   |   Bulutlu gün: %d, güneşli gün: %d'], ...
                sum(O.Uretim_kWh), sum(O.Tuketim_kWh), sum(O.Sebekeden_kWh), ...
                sum(O.Fazla_kWh), sum(O.Maliyet_TL), karsilanan, nnz(bulutlu), nnz(~bulutlu));

            % --- 1) uretim / tuketim (bulutlu gunler gri gölgeli) ---
            ax = app.AylikAxes1;
            cla(ax);
            hold(ax, 'on');
            ymax = max(1, 1.5 * max([O.Uretim_kWh; O.Tuketim_kWh]));
            bas = find(diff([0; bulutlu(:); 0]) == 1);       % bulutlu bloklarin baslangici
            bit = find(diff([0; bulutlu(:); 0]) == -1) - 1;  % bitisi
            xr = gobjects(0);
            for i = 1:numel(bas)
                xr(end+1) = fill(ax, [bas(i)-0.5 bit(i)+0.5 bit(i)+0.5 bas(i)-0.5], ...
                    [0 0 ymax ymax], app.RENK_GRI, 'FaceAlpha', 0.18, 'EdgeColor','none', ...
                    'DisplayName', 'Bulutlu günler'); %#ok<AGROW>
            end
            b = bar(ax, O.Gun, [O.Uretim_kWh O.Tuketim_kWh], 'grouped');
            b(1).FaceColor = app.RENK_GUNES;  b(1).DisplayName = 'Üretim';
            b(2).FaceColor = app.RENK_TUK;    b(2).DisplayName = 'Tüketim';
            hold(ax, 'off');
            title(ax, 'Günlük Üretim ve Tüketim (kWh)');
            xlabel(ax, 'Gün'); ylabel(ax, 'kWh');
            xlim(ax, [0.3 30.7]); ylim(ax, [0 ymax]);
            grid(ax, 'on');
            if isempty(xr), legend(ax, b, 'Location','northeast');
            else,           legend(ax, [b xr(1)], 'Location','northeast'); end

            % --- 2) maliyet (hava durumuna gore renkli) ---
            ax = app.AylikAxes2;
            cla(ax);
            cd = repmat(app.RENK_GUNES, height(O), 1);
            cd(bulutlu,:) = repmat(app.RENK_GRI, nnz(bulutlu), 1);
            bar(ax, O.Gun, O.Maliyet_TL, 'FaceColor', 'flat', 'CData', cd);
            title(ax, 'Günlük Maliyet (TL)  (gri: bulutlu)');
            xlabel(ax, 'Gün'); ylabel(ax, 'TL');
            xlim(ax, [0 31]);
            ylim(ax, [0 max(1, 1.15 * max(O.Maliyet_TL))]);
            grid(ax, 'on');

            % --- 3) cihaz bazli aylik tuketim ---
            ax = app.AylikAxes3;
            cla(ax);
            aylikCihaz = sum(H{:, app.CIHAZ_KOL}, 1);        % kWh (1 saatlik adim)
            [vals, sira] = sort(aylikCihaz, 'ascend');
            barh(ax, vals, 'FaceColor', app.RENK_TUK);
            ax.YTick = 1:numel(vals);
            ax.YTickLabel = app.CIHAZ_AD(sira);
            title(ax, 'Cihaz Bazlı Aylık Tüketim (kWh)');
            xlabel(ax, 'kWh');
            xlim(ax, [0 max(1, 1.2 * max(vals))]);
            grid(ax, 'on');
            for i = 1:numel(vals)
                text(ax, vals(i), i, sprintf(' %.1f', vals(i)), 'VerticalAlignment','middle');
            end

            % --- tablo ---
            T = table(O.Gun, ...
                string(cellfun(@(x) app.trHava(x), cellstr(string(O.Hava_Durumu)), 'UniformOutput', false)), ...
                string(compose('%.1f', O.Uretim_kWh)), string(compose('%.1f', O.Tuketim_kWh)), ...
                string(compose('%.1f', O.Sebekeden_kWh)), string(compose('%.1f', O.Fazla_kWh)), ...
                string(compose('%.2f', O.Maliyet_TL)), ...
                string(compose('%%%.0f', O.Karsilanan_Yuzde)), ...
                'VariableNames', {'Gün','Hava','Üretim (kWh)', ...
                'Tüketim (kWh)','Şebekeden (kWh)','Fazla (kWh)','Maliyet (TL)','Güneşten karşılanan'});
            app.AylikTable.Data = T;
        end
    end
end
