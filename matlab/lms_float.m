%% ============================================================
%  MATLAB FLOATING-POINT REFERENCE - LMS ADAPTIVE FILTER
%
%  Purpose:
%      Independent reference to verify the LMS algorithm.
%
%  IMPORTANT:
%      This version does NOT imitate fixed-point RTL.
%      Data type: double
%	   Kernel: 3 x 3
%
%  Input:
%      noisyXX.hex : 256x256 noisy image, 8-bit unsigned
%      cleanXX.hex : 256x256 clean image, 8-bit unsigned
%
%  Output:
%      filteredXX.hex : filtered image
%
%  Initial weights:
%
%      0 0 0
%      0 1 0
%      0 0 0
%
% =============================================================

clear;
clc;


%% ============================================================
% PARAMETERS
% =============================================================

IMG_H = 256;				% image height
IMG_W = 256;				% image width

NUM_TAPS = 9;				% filter taps

MU = 2^-20;				    % Mu coefficient

NUM_DEBUG_PIXELS = 10;		% Num of first pixels to be printed


%% ============================================================
% INPUT FILE NAME
% =============================================================

clean_filename = input( ...
    'Enter clean HEX file name (e.g. clean01.hex): ', 's');

noisy_filename = input( ...
    'Enter noisy HEX file name (e.g. noisy01.hex): ', 's');


%% ============================================================
% GET FILE SUFFIX
% =============================================================

[~, clean_base, ~] = fileparts(clean_filename);	    % clean_base = cleanXX
[~, noisy_base, ~] = fileparts(noisy_filename);	    % noisy_base = noisyXX

if ~startsWith(clean_base, 'clean')
    error('Clean file must have format cleanXX.hex.');
end

if ~startsWith(noisy_base, 'noisy')
    error('Noisy file must have format noisyXX.hex.');
end

% Get suffix after 'clean' and 'noisy'
clean_suffix = extractAfter(clean_base, 'clean');
noisy_suffix = extractAfter(noisy_base, 'noisy');

% Check if 2 file same suffix or not
if ~strcmp(clean_suffix, noisy_suffix)
    error( ...
        'Clean and noisy files must have the same suffix. ' + ...
        'Example: clean01.hex and noisy01.hex.');
end


%% ============================================================
% READ noisyXX.hex
% =============================================================

fprintf('============================================\n');
fprintf('READ %s\n', noisy_filename);
fprintf('============================================\n');

fid = fopen(noisy_filename, 'r');

if fid == -1
    error('Cannot open %s.', noisy_filename);
end

noisy_data = textscan(fid, '%2x');	    % eg: noisy_data = { [12; 35; 100; 255..] };

fclose(fid);

noisy_data = noisy_data{1};		        % change into eg: noisy_data = [12; 35; 100; 255..];

% Check number of pixels
if numel(noisy_data) ~= IMG_H * IMG_W
    error( ...
        '%s contains %d pixels, expected %d.', ...
        noisy_filename, numel(noisy_data), IMG_H * IMG_W);
end

% Convert noisy_data into image
noisy_img = uint8(reshape(noisy_data, [IMG_W IMG_H]).');	


%% ============================================================
% READ cleanXX.hex
% =============================================================

fprintf('============================================\n');
fprintf('READ %s\n', clean_filename);
fprintf('============================================\n');

fid = fopen(clean_filename, 'r');

if fid == -1
    error('Cannot open %s.', clean_filename);
end

clean_data = textscan(fid, '%2x');

fclose(fid);

clean_data = clean_data{1};

if numel(clean_data) ~= IMG_H * IMG_W
    error( ...
        '%s contains %d pixels, expected %d.', ...
        clean_filename, numel(clean_data), IMG_H * IMG_W);
end

clean_img = uint8(reshape(clean_data, [IMG_W IMG_H]).');


%% ============================================================
% INITIALIZE OUTPUT
% =============================================================

filtered_img = zeros(IMG_H, IMG_W, 'uint8');
filtered_filename = ['filtered' char(clean_suffix) '.hex'];


%% ============================================================
% INITIALIZE LMS WEIGHTS
% =============================================================

w = zeros(NUM_TAPS, 1, 'double');
w(5) = 1.0;


%% ============================================================
% DEBUG
% =============================================================

fprintf('\n');
fprintf('============================================\n');
fprintf('START FLOATING-POINT LMS\n');
fprintf('============================================\n');

fprintf('Clean input : %s\n', clean_filename);
fprintf('Noisy input : %s\n', noisy_filename);
fprintf('Output      : %s\n', filtered_filename);

fprintf('Image       : %d x %d\n', IMG_H, IMG_W);
fprintf('Kernel      : 3 x 3\n');
fprintf('Data type   : double\n');
fprintf('mu          : %.12f\n', MU);
fprintf('Valid area  : 254 x 254\n');
fprintf('Initial w5  : %.6f\n', w(5));
fprintf('============================================\n');


%% ============================================================
% INITIALIZE CONVERGENCE & STATISTICS
% =============================================================

% Convergence data
NUM_VALID = (IMG_H - 2) * (IMG_W - 2);			    % Total num of pixels to be processed
MA_WINDOW = 500;						            % Moving average window size

sq_error_history       = zeros(NUM_VALID, 1);		% NUM_VALID x 1 matrix, contain squared error of each pixel
mse_cumulative_history = zeros(NUM_VALID, 1);		% contain accumulative MSE value after each processed pixel
mse_window_history     = zeros(NUM_VALID, 1);		% contain moving-avg MSE value after each processed pixel
weight_history         = zeros(NUM_VALID, NUM_TAPS);

% Statistics
num_valid = 0;		    % num of pixel processed
max_abs_error = 0;		% max absolute error |e(n)|
max_abs_output = 0;		% max absolute output |y(n)|
mse_acc = 0;			% MSE accumulation


%% ============================================================
% LMS FILTER
% =============================================================

for y = 2:IMG_H-1

    for x = 2:IMG_W-1

        %% ----------------------------------------------------
        % EXTRACT 3x3 KERNEL
        %
        % Raster order:
        %
        % x00 x01 x02
        % x10 x11 x12
        % x20 x21 x22
        %
        % X:
        %
        % [x00
        %  x01
        %  x02
        %  x10
        %  x11
        %  x12
        %  x20
        %  x21
        %  x22]
        % -----------------------------------------------------

        X = double([
            noisy_img(y-1, x-1);
            noisy_img(y-1, x);
            noisy_img(y-1, x+1);

            noisy_img(y,   x-1);
            noisy_img(y,   x);
            noisy_img(y,   x+1);

            noisy_img(y+1, x-1);
            noisy_img(y+1, x);
            noisy_img(y+1, x+1)
        ]);

        d = double(clean_img(y, x));		% desired signal

        w_before = w;				        % save weight before update

        y_estimate = w' * X;			    % value of output pixel

        error_value = d - y_estimate;		% error value

        % LMS UPDATE
        dw = 2 * MU * error_value * X;
        w = w + dw;					        % new weight

        %% ----------------------------------------------------
        % OUTPUT PIXEL
        %
        % This saturation is ONLY for storing the image.
        % It does NOT affect LMS weight update.
        % -----------------------------------------------------

        if y_estimate < 0
            pixel = uint8(0);

        elseif y_estimate > 255
            pixel = uint8(255);

        else
            pixel = uint8(round(y_estimate));
        end

        filtered_img(y, x) = pixel;


        % STATISTICS
        num_valid = num_valid + 1;
        max_abs_error = max(max_abs_error, abs(error_value));
        max_abs_output = max(max_abs_output, abs(y_estimate));
        mse_acc = mse_acc + error_value^2;


        % SAVE CONVERGENCE DATA
        sq_error_history(num_valid) = error_value^2;			    % Squared error of current pixel
        mse_cumulative_history(num_valid) = mse_acc / num_valid;	% MSE accumulated from 1st pixel to current pixel

        window_start = max(1, num_valid - MA_WINDOW + 1);		    % Moving-average MSE
        mse_window_history(num_valid) = ...
            mean(sq_error_history(window_start:num_valid));
       
        weight_history(num_valid, :) = w.';				            % Save current weight


        % DEBUG FIRST N PIXELS
        if num_valid <= NUM_DEBUG_PIXELS

            fprintf('\n');
            fprintf('================================================\n');
            fprintf('PIXEL #%d\n', num_valid);
            fprintf('Position : x=%d, y=%d\n', x, y);
            fprintf('================================================\n');

            fprintf('\nInput X:\n');

            fprintf('%8.3f %8.3f %8.3f\n', ...
                X(1), X(2), X(3));

            fprintf('%8.3f %8.3f %8.3f\n', ...
                X(4), X(5), X(6));

            fprintf('%8.3f %8.3f %8.3f\n', ...
                X(7), X(8), X(9));


            fprintf('\nDesired d        = %.12f\n', d);

            fprintf('Output y         = %.12f\n', y_estimate);

            fprintf('Error e          = %.12f\n', error_value);


            fprintf('\nWeights BEFORE:\n');

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w_before(1), ...
                w_before(2), ...
                w_before(3));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w_before(4), ...
                w_before(5), ...
                w_before(6));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w_before(7), ...
                w_before(8), ...
                w_before(9));


            fprintf('\nWeight update dw:\n');

            fprintf('%12.6f %12.6f %12.6f\n', ...
                dw(1), ...
                dw(2), ...
                dw(3));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                dw(4), ...
                dw(5), ...
                dw(6));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                dw(7), ...
                dw(8), ...
                dw(9));


            fprintf('\nWeights AFTER:\n');

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w(1), ...
                w(2), ...
                w(3));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w(4), ...
                w(5), ...
                w(6));

            fprintf('%12.6f %12.6f %12.6f\n', ...
                w(7), ...
                w(8), ...
                w(9));


            fprintf('\nAbsolute values:\n');

            fprintf('|y|            = %.12f\n', abs(y_estimate));

            fprintf('|e|            = %.12f\n', abs(error_value));

            fprintf('max(|w|)       = %.12f\n', max(abs(w)));

            fprintf('max(|dw|)      = %.12f\n', max(abs(dw)));

            fprintf('================================================\n');

        end


        % NUMERICAL EXPLOSION OCCURS -> STOP
        if ~isfinite(y_estimate) || ...
           ~isfinite(error_value) || ...
           any(~isfinite(w))

            fprintf('\n');
            fprintf('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n');
            fprintf('NUMERICAL DIVERGENCE DETECTED\n');
            fprintf('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n');

            fprintf('Pixel       : %d\n', num_valid);
            fprintf('Position    : x=%d, y=%d\n', x, y);

            fprintf('y           : %.12e\n', y_estimate);
            fprintf('error       : %.12e\n', error_value);

            error('Floating-point LMS diverged.');
        end
    end
end


%% ============================================================
% FINAL STATISTICS
% =============================================================

mse = mse_acc / num_valid;

fprintf('\n');
fprintf('============================================\n');
fprintf('FLOATING-POINT LMS COMPLETE\n');
fprintf('============================================\n');

fprintf('Valid pixels       : %d\n', num_valid);
fprintf('Expected           : %d\n', (IMG_H-2)*(IMG_W-2));

fprintf('\nStatistics:\n');

fprintf('MSE                : %.12e\n', mse);

fprintf('RMSE               : %.12e\n', sqrt(mse));

fprintf('Maximum |error|    : %.12e\n', max_abs_error);

fprintf('Maximum |output|   : %.12e\n', max_abs_output);

fprintf('Maximum |weight|   : %.12e\n', max(abs(w)));


%% ============================================================
% FINAL WEIGHTS
% =============================================================

fprintf('\n');
fprintf('============================================\n');
fprintf('FINAL LMS WEIGHTS\n');
fprintf('============================================\n');

fprintf('%16.8f %16.8f %16.8f\n', ...
    w(1), w(2), w(3));

fprintf('%16.8f %16.8f %16.8f\n', ...
    w(4), w(5), w(6));

fprintf('%16.8f %16.8f %16.8f\n', ...
    w(7), w(8), w(9));


%% ============================================================
% WRITE FILTERED OUTPUT
% =============================================================

fprintf('\n');
fprintf('============================================\n');
fprintf('WRITE %s\n', filtered_filename);
fprintf('============================================\n');

fid = fopen(filtered_filename, 'w');

if fid == -1
    error('Cannot create %s', filtered_filename);
end

data = filtered_img.';

count = fprintf(fid, '%02X\n', data(:));

fclose(fid);

info = dir(filtered_filename);

fprintf('fprintf characters : %d\n', count);
fprintf('File size          : %d bytes\n', info.bytes);
fprintf('Output file        : %s\n', fullfile(pwd, filtered_filename));


%% ============================================================
% OUTPUT STATISTICS
% =============================================================

fprintf('\n');
fprintf('Output image:\n');

fprintf('Min pixel          : %d\n', min(data(:)));

fprintf('Max pixel          : %d\n', max(data(:)));

fprintf('Non-zero pixels    : %d\n', nnz(data));

fprintf('Saturated 0 pixels : %d\n', sum(data(:) == 0));

fprintf('Saturated 255 px   : %d\n', sum(data(:) == 255));

fprintf('============================================\n');


%% ============================================================
% FIGURE 1: LMS CONVERGENCE
% =============================================================

mse_cumulative_history = mse_cumulative_history(1:num_valid);
mse_window_history     = mse_window_history(1:num_valid);
weight_history         = weight_history(1:num_valid, :);

figure('Name', 'LMS Convergence', ...
    'NumberTitle', 'off');

tiledlayout(2,1);


% MSE: ACCUMULATIVE + MOVING AVERAGE
nexttile;

plot(1:num_valid, mse_cumulative_history, ...
    'LineWidth', 1.2);
hold on;

plot(1:num_valid, mse_window_history, ...
    'LineWidth', 1.2);

grid on;

xlabel('Processed pixel');
ylabel('MSE');

title('LMS MSE Convergence');

legend('Cumulative MSE', ...
    sprintf('Moving Average MSE (%d samples)', MA_WINDOW), ...
    'Location', 'best');

hold off;


% WEIGHT CONVERGENCE
nexttile;

plot(1:num_valid, weight_history, ...
    'LineWidth', 1.0);

grid on;

xlabel('Processed pixel');
ylabel('Weight value');

title('LMS Weight Convergence');

legend('w_1','w_2','w_3','w_4','w_5', ...
    'w_6','w_7','w_8','w_9', ...
    'Location', 'eastoutside');



%% ============================================================
% FIGURE 2: IMAGE COMPARISON
% =============================================================

figure('Name', 'Image Comparison', ...
    'NumberTitle', 'off');

tiledlayout(1,3);

% Clean image
nexttile;
imshow(clean_img);
title('Clean Image');

% Noisy image
nexttile;
imshow(noisy_img);
title('Noisy Image');

% Filtered image
nexttile;
imshow(filtered_img);
title('Filtered Image');


%% ============================================================
% MSE COMPARISON: NOISY vs CLEAN, FILTERED vs CLEAN
% Ignore 1-pixel border
% =============================================================

% Remove 1-pixel border
clean_valid    = double(clean_img(2:end-1, 2:end-1));
noisy_valid    = double(noisy_img(2:end-1, 2:end-1));
filtered_valid = double(filtered_img(2:end-1, 2:end-1));

% Noisy vs Clean MSE - RMSE
mse_noisy = mean((noisy_valid(:) - clean_valid(:)).^2);
rmse_noisy = sqrt(mse_noisy);

% Filtered vs Clean MSE - RMSE
mse_filtered = mean((filtered_valid(:) - clean_valid(:)).^2);
rmse_filtered = sqrt(mse_filtered);


fprintf('\n============================================\n');
fprintf('MSE COMPARISON (VALID REGION 254x254)\n');
fprintf('============================================\n');

fprintf('Noisy    vs Clean:\n');
fprintf('MSE      : %.12e\n', mse_noisy);
fprintf('RMSE     : %.12e\n', rmse_noisy);

fprintf('\nFiltered vs Clean:\n');
fprintf('MSE      : %.12e\n', mse_filtered);
fprintf('RMSE     : %.12e\n', rmse_filtered);

fprintf('\nMSE improvement:\n');
fprintf('Reduction: %.2f %%\n', ...
    (mse_noisy - mse_filtered) / mse_noisy * 100);

fprintf('============================================\n');
