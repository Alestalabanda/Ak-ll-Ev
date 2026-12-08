function kok = kokBul()
% kokBul  Proje kok klasorunu dondurur.
%   .m dosyalari proje kokunde veya kok/src/ icinde durabilir; ikisinde de dogru calisir.
    klasor = fileparts(mfilename('fullpath'));
    [~, ad] = fileparts(klasor);
    if strcmpi(ad, 'src')
        kok = fileparts(klasor);
    else
        kok = klasor;
    end
end
