function olusturModel()
% olusturModel.m -> akilliEv.slx modelini otomatik olusturur (bir kez calistir)
% Model: From Workspace (girdi) -> Gain (K, toplam tuketimi hesaplar) -> To Workspace (cikti)
kok = kokBul();
mdl = 'akilliEv';
if bdIsLoaded(mdl), close_system(mdl, 0); end
if isfile(fullfile(kok, [mdl '.slx'])), delete(fullfile(kok, [mdl '.slx'])); end

new_system(mdl);

add_block('simulink/Sources/From Workspace', [mdl '/Girdi'], ...
    'VariableName', 'girdi', 'SampleTime', '1', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value', ...
    'Position', [50 50 150 100]);

add_block('simulink/Math Operations/Gain', [mdl '/Hesap'], ...
    'Gain', 'K', 'Multiplication', 'Matrix(K*u)', ...
    'Position', [230 50 300 100]);

add_block('simulink/Sinks/To Workspace', [mdl '/Cikti'], ...
    'VariableName', 'cikti', 'SaveFormat', 'Timeseries', ...
    'Position', [380 50 480 100]);

add_line(mdl, 'Girdi/1', 'Hesap/1');
add_line(mdl, 'Hesap/1', 'Cikti/1');

% Zaman birimi = saat, 1 saatlik adimlar. StopTime calistirSim tarafindan
% gune gore (23 = gunluk, 719 = aylik) verilir.
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', ...
    'FixedStep', '1', 'StartTime', '0', 'StopTime', '23');

save_system(mdl, fullfile(kok, mdl));
close_system(mdl);
disp('akilliEv.slx olusturuldu.');
end
