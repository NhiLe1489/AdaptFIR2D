%% ============================================================
%  MATLAB FIXED-POINT REFERENCE - RTL-MATCHED LMS
%
%  Purpose:
%      Bit-accurate integer reference model for:
%
%          kernel_extract
%          adaptive_filter_lms
%
%  Input:
%      cleanXX.hex : 256x256 clean image, 8-bit unsigned
%      noisyXX.hex : 256x256 noisy image, 8-bit unsigned
%
%  Output:
%      filteredXX.hex
%
%  Default RTL parameters:
%
%      MU_SHIFT       = 19
%      WEIGHT_W       = 16
%      WEIGHT_FRAC_W  = 14
%
%      Weight format = Q2.14
%
%  IMPORTANT:
%
%      This code intentionally does NOT use floating-point LMS.
%
%      All LMS calculations follow the integer arithmetic
%      implemented in the RTL.
%
% ============================================================

clear;
clc;

%% ============================================================
% IMAGE PARAMETERS
% ============================================================

IMG_H = 256;
IMG_W = 256;

NUM_TAPS = 9;

%% ============================================================
% USER INPUT
% ============================================================

clean_filename = input( ...
    'Enter clean HEX file name (e.g. clean01.hex): ', 's');

noisy_filename = input( ...
    'Enter noisy HEX file name (e.g. noisy01.hex): ', 's');

fprintf('\n');

fprintf('============================================================\n');
fprintf('FIXED-POINT PARAMETERS\n');
fprintf('============================================================\n');

MU_SHIFT = input( ...
    'Enter MU_SHIFT (RTL default = 19): ');

WEIGHT_W = input( ...
    'Enter total weight width (RTL default = 16): ');

WEIGHT_FRAC_W = input( ...
    'Enter fractional bits (RTL default = 14): ');

fprintf('\n');

%% ============================================================
% CHECK FIXED-POINT PARAMETERS
% ============================================================

if isempty(MU_SHIFT) || ~isscalar(MU_SHIFT) || ...
        MU_SHIFT < 0 || floor(MU_SHIFT) ~= MU_SHIFT
    error('MU_SHIFT must be a non-negative integer.');
end

if isempty(WEIGHT_W) || ~isscalar(WEIGHT_W) || ...
        WEIGHT_W < 2 || floor(WEIGHT_W) ~= WEIGHT_W
    error('WEIGHT_W must be an integer >= 2.');
end

if isempty(WEIGHT_FRAC_W) || ~isscalar(WEIGHT_FRAC_W) || ...
        WEIGHT_FRAC_W < 0 || ...
        floor(WEIGHT_FRAC_W) ~= WEIGHT_FRAC_W
    error('WEIGHT_FRAC_W must be a non-negative integer.');
end

if WEIGHT_FRAC_W >= WEIGHT_W
    error('WEIGHT_FRAC_W must be smaller than WEIGHT_W.');
end

SHIFT_AMOUNT = MU_SHIFT - WEIGHT_FRAC_W;

if SHIFT_AMOUNT < 0
    error(['MU_SHIFT must be >= WEIGHT_FRAC_W. ' ...
           'RTL uses SHIFT_AMOUNT = MU_SHIFT - WEIGHT_FRAC_W.']);
end

%% ============================================================
% GET FILE SUFFIX
% ============================================================

[~, clean_base, ~] = fileparts(clean_filename);
[~, noisy_base, ~] = fileparts(noisy_filename);

if ~startsWith(clean_base, 'clean')
    error('Clean file must have format cleanXX.hex.');
end

if ~startsWith(noisy_base, 'noisy')
    error('Noisy file must have format noisyXX.hex.');
end

clean_suffix = extractAfter(clean_base, 'clean');
noisy_suffix = extractAfter(noisy_base, 'noisy');

if ~strcmp(clean_suffix, noisy_suffix)
    error([ ...
        'Clean and noisy files must have the same suffix. ' ...
        'Example: clean01.hex and noisy01.hex.' ...
    ]);
end

filtered_filename = ['filtered' char(clean_suffix) '.hex'];

%% ============================================================
% DERIVED FIXED-POINT PARAMETERS
% ============================================================

WEIGHT_SCALE = 2^WEIGHT_FRAC_W;

WEIGHT_MAX = 2^(WEIGHT_W - 1) - 1;
WEIGHT_MIN = -2^(WEIGHT_W - 1);

WEIGHT_ONE = WEIGHT_SCALE;

%% ============================================================
% DISPLAY PARAMETERS
% ============================================================

fprintf('============================================================\n');
fprintf('RTL-MATCHED FIXED-POINT LMS\n');
fprintf('============================================================\n');

fprintf('Clean input       : %s\n', clean_filename);
fprintf('Noisy input       : %s\n', noisy_filename);
fprintf('Output            : %s\n', filtered_filename);

fprintf('\n');

fprintf('Image             : %d x %d\n', IMG_H, IMG_W);
fprintf('Kernel            : 3 x 3\n');

fprintf('\n');

fprintf('MU_SHIFT          : %d\n', MU_SHIFT);
fprintf('WEIGHT_W          : %d\n', WEIGHT_W);
fprintf('WEIGHT_FRAC_W     : %d\n', WEIGHT_FRAC_W);
fprintf('Weight scale      : 2^%d = %d\n', ...
    WEIGHT_FRAC_W, WEIGHT_SCALE);

fprintf('Weight range      : [%d, %d]\n', ...
    WEIGHT_MIN, WEIGHT_MAX);

fprintf('SHIFT_AMOUNT      : %d\n', SHIFT_AMOUNT);

fprintf('\n');

fprintf('Weight format     : Q2.%d (for 16-bit configuration)\n', ...
    WEIGHT_FRAC_W);

fprintf('Initial w5        : %d (%f)\n', ...
    WEIGHT_ONE, WEIGHT_ONE / WEIGHT_SCALE);

fprintf('Valid area        : %d x %d\n', ...
    IMG_H - 2, IMG_W - 2);

fprintf('============================================================\n');

%% ============================================================
% READ NOISY IMAGE
% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('READ %s\n', noisy_filename);
fprintf('============================================================\n');

fid = fopen(noisy_filename, 'r');

if fid == -1
    error('Cannot open %s.', noisy_filename);
end

noisy_data = textscan(fid, '%2x');

fclose(fid);

noisy_data = noisy_data{1};

if numel(noisy_data) ~= IMG_H * IMG_W
    error( ...
        '%s contains %d pixels, expected %d.', ...
        noisy_filename, numel(noisy_data), IMG_H * IMG_W);
end

% HEX file is raster order.
% MATLAB image is reconstructed exactly as in the floating reference.

noisy_img = uint8(reshape(noisy_data, [IMG_W IMG_H]).');

%% ============================================================
% READ CLEAN IMAGE
% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('READ %s\n', clean_filename);
fprintf('============================================================\n');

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
% ============================================================

% Exactly like RTL:
%
% kernel_valid = 0 for border pixels
% pixel_out    = 0 when kernel_valid = 0
%
% Therefore border remains zero.

filtered_img = zeros(IMG_H, IMG_W, 'uint8');

%% ============================================================
% INITIALIZE LMS WEIGHTS
% ============================================================

% RTL:
%
% w1 = 0
% w2 = 0
% w3 = 0
% w4 = 0
% w5 = 1.0 = 2^WEIGHT_FRAC_W
% w6 = 0
% w7 = 0
% w8 = 0
% w9 = 0

w = zeros(NUM_TAPS, 1, 'int64');

w(5) = int64(WEIGHT_ONE);

%% ============================================================
% CONVERGENCE / STATISTICS
% ============================================================

NUM_VALID = (IMG_H - 2) * (IMG_W - 2);

MA_WINDOW = 500;

sq_error_history       = zeros(NUM_VALID, 1);
mse_cumulative_history = zeros(NUM_VALID, 1);
mse_window_history     = zeros(NUM_VALID, 1);

weight_history = zeros(NUM_VALID, NUM_TAPS);

num_valid = 0;

max_abs_error  = 0;
max_abs_output = 0;

mse_acc = 0;

%% ============================================================
% DEBUG
% ============================================================

NUM_DEBUG_PIXELS = 10;

fprintf('\n');
fprintf('============================================================\n');
fprintf('START RTL-MATCHED FIXED-POINT LMS\n');
fprintf('============================================================\n');

%% ============================================================
% LMS FILTER
% ============================================================

%
% IMPORTANT:
%
% RTL kernel_extract generates:
%
%       k1 k2 k3
%       k4 k5 k6
%       k7 k8 k9
%
% corresponding to:
%
% noisy(y-1,x-1)  noisy(y-1,x)  noisy(y-1,x+1)
% noisy(y,  x-1)  noisy(y,  x)  noisy(y,  x+1)
% noisy(y+1,x-1)  noisy(y+1,x)  noisy(y+1,x+1)
%
% when the center pixel is (y,x).
%
% desired_aligned corresponds to:
%
%       clean(y,x)
%
% because desired_fifo has IMG_W+1 = 257 entries.
%
% Therefore the valid processing order is exactly:
%
%       y = 2 ... IMG_H-1
%       x = 2 ... IMG_W-1
%
% which is raster order.
%

for y = 2:IMG_H-1

    for x = 2:IMG_W-1

        %% --------------------------------------------------------
        % EXTRACT RTL KERNEL
        % ---------------------------------------------------------

        k = int64([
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

        % Desired signal from clean image.
        %
        % This corresponds to desired_aligned in RTL.

        desired = int64(clean_img(y, x));

        %% --------------------------------------------------------
        % SAVE WEIGHTS BEFORE UPDATE
        % ---------------------------------------------------------

        w_before = w;

        %% --------------------------------------------------------
        % RTL MAC
        % ---------------------------------------------------------

        %
        % RTL:
        %
        % signed_k = {1'b0, k}
        %
        % Therefore k is explicitly positive signed integer.
        %
        % m_i = signed_k_i * w_i
        %
        % y_acc = sum(m_i)
        %
        % y_acc is still in Q*.WEIGHT_FRAC_W.
        %

        products = k .* w;

        y_acc = sum(products);

        %% --------------------------------------------------------
        % FIXED-POINT -> INTEGER
        % ---------------------------------------------------------

        %
        % RTL:
        %
        % y_int = y_acc >>> WEIGHT_FRAC_W;
        %
        % For positive and negative signed values, arithmetic
        % right shift corresponds to floor(y_acc / 2^F).
        %

        y_int = floor_div_pow2(y_acc, WEIGHT_FRAC_W);

        %% --------------------------------------------------------
        % OUTPUT SATURATION
        % ---------------------------------------------------------

        %
        % RTL:
        %
        % if (y_int < 0)
        %     y_out = 0;
        % else if (y_int > 255)
        %     y_out = 255;
        % else
        %     y_out = y_int[7:0];
        %

        if y_int < 0

            pixel = int64(0);

        elseif y_int > 255

            pixel = int64(255);

        else

            pixel = y_int;

        end

        filtered_img(y, x) = uint8(pixel);

        %% --------------------------------------------------------
        % LMS ERROR
        % ---------------------------------------------------------

        %
        % RTL:
        %
        % error = desired_aligned - y_int
        %
        % IMPORTANT:
        %
        % error uses y_int AFTER the fixed-point right shift.
        % It does NOT use y_acc / 2^F as a floating-point value.
        %

        error_value = desired - y_int;

        %% --------------------------------------------------------
        % LMS UPDATE
        % ---------------------------------------------------------

        %
        % RTL:
        %
        % dw_temp = error * signed_k
        %
        % dw = dw_temp >>> SHIFT_AMOUNT
        %
        % SHIFT_AMOUNT = MU_SHIFT - WEIGHT_FRAC_W
        %
        % For default RTL:
        %
        % MU_SHIFT       = 19
        % WEIGHT_FRAC_W  = 14
        %
        % SHIFT_AMOUNT   = 5
        %
        % Therefore:
        %
        % dw_Q2.14 = (error * k) >>> 5
        %

        dw_temp = error_value .* k;

        dw = zeros(NUM_TAPS, 1, 'int64');

        for tap = 1:NUM_TAPS
            dw(tap) = floor_div_pow2( ...
                dw_temp(tap), SHIFT_AMOUNT);
        end

        %% --------------------------------------------------------
        % UPDATE WEIGHTS
        % ---------------------------------------------------------

        w_temp = w + dw;

        %
        % RTL:
        %
        % saturate_weight(w_temp)
        %
        % to:
        %
        % [WEIGHT_MIN, WEIGHT_MAX]
        %

        w = min(max(w_temp, int64(WEIGHT_MIN)), ...
                int64(WEIGHT_MAX));

        %% --------------------------------------------------------
        % STATISTICS
        % ---------------------------------------------------------

        num_valid = num_valid + 1;

        max_abs_error = max(max_abs_error, ...
                            abs(double(error_value)));

        max_abs_output = max(max_abs_output, ...
                             abs(double(y_int)));

        mse_acc = mse_acc + double(error_value)^2;

        sq_error_history(num_valid) = ...
            double(error_value)^2;

        mse_cumulative_history(num_valid) = ...
            mse_acc / num_valid;

        window_start = max( ...
            1, ...
            num_valid - MA_WINDOW + 1);

        mse_window_history(num_valid) = ...
            mean(sq_error_history(window_start:num_valid));

        %
        % Store REAL weight values for plotting.
        %
        % The actual RTL weight remains integer Q2.14.
        %

        weight_history(num_valid, :) = ...
            double(w).' / WEIGHT_SCALE;

        %% --------------------------------------------------------
        % DEBUG FIRST N PIXELS
        % ---------------------------------------------------------

        if num_valid <= NUM_DEBUG_PIXELS

            fprintf('\n');
            fprintf('================================================\n');
            fprintf('PIXEL #%d\n', num_valid);
            fprintf('Position : x=%d, y=%d\n', x, y);
            fprintf('================================================\n');

            fprintf('\nInput kernel:\n');

            fprintf('%8d %8d %8d\n', ...
                k(1), k(2), k(3));

            fprintf('%8d %8d %8d\n', ...
                k(4), k(5), k(6));

            fprintf('%8d %8d %8d\n', ...
                k(7), k(8), k(9));

            fprintf('\nDesired        = %d\n', desired);

            fprintf('y_acc          = %d\n', y_acc);

            fprintf('y_int          = %d\n', y_int);

            fprintf('pixel_out      = %d\n', pixel);

            fprintf('error          = %d\n', error_value);

            fprintf('\nWeights BEFORE [Q integer]:\n');

            fprintf('%8d %8d %8d\n', ...
                w_before(1), ...
                w_before(2), ...
                w_before(3));

            fprintf('%8d %8d %8d\n', ...
                w_before(4), ...
                w_before(5), ...
                w_before(6));

            fprintf('%8d %8d %8d\n', ...
                w_before(7), ...
                w_before(8), ...
                w_before(9));

            fprintf('\nDelta weights:\n');

            fprintf('%8d %8d %8d\n', ...
                dw(1), dw(2), dw(3));

            fprintf('%8d %8d %8d\n', ...
                dw(4), dw(5), dw(6));

            fprintf('%8d %8d %8d\n', ...
                dw(7), dw(8), dw(9));

            fprintf('\nWeights AFTER [Q integer]:\n');

            fprintf('%8d %8d %8d\n', ...
                w(1), w(2), w(3));

            fprintf('%8d %8d %8d\n', ...
                w(4), w(5), w(6));

            fprintf('%8d %8d %8d\n', ...
                w(7), w(8), w(9));

            fprintf('\nWeights AFTER [real]:\n');

            fprintf('%12.8f %12.8f %12.8f\n', ...
                double(w(1))/WEIGHT_SCALE, ...
                double(w(2))/WEIGHT_SCALE, ...
                double(w(3))/WEIGHT_SCALE);

            fprintf('%12.8f %12.8f %12.8f\n', ...
                double(w(4))/WEIGHT_SCALE, ...
                double(w(5))/WEIGHT_SCALE, ...
                double(w(6))/WEIGHT_SCALE);

            fprintf('%12.8f %12.8f %12.8f\n', ...
                double(w(7))/WEIGHT_SCALE, ...
                double(w(8))/WEIGHT_SCALE, ...
                double(w(9))/WEIGHT_SCALE);

        end

    end

end

%% ============================================================
% FINAL STATISTICS
% ============================================================

mse = mse_acc / num_valid;

fprintf('\n');
fprintf('============================================================\n');
fprintf('FIXED-POINT LMS COMPLETE\n');
fprintf('============================================================\n');

fprintf('Valid pixels       : %d\n', num_valid);
fprintf('Expected           : %d\n', NUM_VALID);

fprintf('\n');

fprintf('MSE                : %.12e\n', mse);
fprintf('RMSE               : %.12e\n', sqrt(mse));

fprintf('Maximum |error|    : %.12e\n', max_abs_error);
fprintf('Maximum |y_int|    : %.12e\n', max_abs_output);

fprintf('\n');

fprintf('Maximum |weight|   : %.12e\n', ...
    max(abs(double(w))) / WEIGHT_SCALE);

%% ============================================================
% FINAL WEIGHTS
% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('FINAL LMS WEIGHTS\n');
fprintf('============================================================\n');

fprintf('Fixed-point integer values:\n');

fprintf('%12d %12d %12d\n', ...
    w(1), w(2), w(3));

fprintf('%12d %12d %12d\n', ...
    w(4), w(5), w(6));

fprintf('%12d %12d %12d\n', ...
    w(7), w(8), w(9));

fprintf('\n');

fprintf('Real values:\n');

fprintf('%12.8f %12.8f %12.8f\n', ...
    double(w(1))/WEIGHT_SCALE, ...
    double(w(2))/WEIGHT_SCALE, ...
    double(w(3))/WEIGHT_SCALE);

fprintf('%12.8f %12.8f %12.8f\n', ...
    double(w(4))/WEIGHT_SCALE, ...
    double(w(5))/WEIGHT_SCALE, ...
    double(w(6))/WEIGHT_SCALE);

fprintf('%12.8f %12.8f %12.8f\n', ...
    double(w(7))/WEIGHT_SCALE, ...
    double(w(8))/WEIGHT_SCALE, ...
    double(w(9))/WEIGHT_SCALE);

%% ============================================================
% WRITE FILTERED HEX
% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('WRITE %s\n', filtered_filename);
fprintf('============================================================\n');

fid = fopen(filtered_filename, 'w');

if fid == -1
    error('Cannot create %s.', filtered_filename);
end

%
% RTL receives pixels in raster order.
%
% MATLAB matrix is [row, column].
%
% Therefore transpose before writing:
%
%     filtered_img.'
%
% exactly like the original floating-point reference.
%

data = filtered_img.';

fprintf(fid, '%02X\n', data(:));

fclose(fid);

info = dir(filtered_filename);

fprintf('File size          : %d bytes\n', info.bytes);
fprintf('Output file        : %s\n', ...
    fullfile(pwd, filtered_filename));

%% ============================================================
% IMAGE STATISTICS
% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('OUTPUT IMAGE STATISTICS\n');
fprintf('============================================================\n');

fprintf('Min pixel          : %d\n', min(data(:)));
fprintf('Max pixel          : %d\n', max(data(:)));

fprintf('Zero pixels        : %d\n', ...
    sum(data(:) == 0));

fprintf('255 pixels         : %d\n', ...
    sum(data(:) == 255));

fprintf('Non-zero pixels    : %d\n', ...
    nnz(data));

%% ============================================================
% MSE COMPARISON
% ============================================================

%
% Use the same valid 254x254 region as the original
% floating-point MATLAB reference.
%
% NOTE:
% This MSE is calculated against the STORED uint8 output,
% exactly as the image actually written to filteredXX.hex.
%

clean_valid = double(clean_img(2:end-1, 2:end-1));
noisy_valid = double(noisy_img(2:end-1, 2:end-1));
filtered_valid = double(filtered_img(2:end-1, 2:end-1));

mse_noisy = mean( ...
    (noisy_valid(:) - clean_valid(:)).^2);

rmse_noisy = sqrt(mse_noisy);

mse_filtered = mean( ...
    (filtered_valid(:) - clean_valid(:)).^2);

rmse_filtered = sqrt(mse_filtered);

fprintf('\n');
fprintf('============================================================\n');
fprintf('MSE COMPARISON - VALID REGION 254x254\n');
fprintf('============================================================\n');

fprintf('Noisy vs Clean:\n');
fprintf('MSE      : %.12e\n', mse_noisy);
fprintf('RMSE     : %.12e\n', rmse_noisy);

fprintf('\n');

fprintf('Filtered vs Clean:\n');
fprintf('MSE      : %.12e\n', mse_filtered);
fprintf('RMSE     : %.12e\n', rmse_filtered);

fprintf('\n');

fprintf('MSE improvement:\n');
fprintf('Reduction: %.2f %%\n', ...
    (mse_noisy - mse_filtered) / mse_noisy * 100);

%% ============================================================
% FIGURE 1 - LMS CONVERGENCE
% ============================================================

mse_cumulative_history = ...
    mse_cumulative_history(1:num_valid);

mse_window_history = ...
    mse_window_history(1:num_valid);

weight_history = ...
    weight_history(1:num_valid, :);

figure( ...
    'Name', 'LMS Fixed-Point Convergence', ...
    'NumberTitle', 'off');

tiledlayout(2,1);

%% ------------------------------------------------------------
% MSE
% ------------------------------------------------------------

nexttile;

plot( ...
    1:num_valid, ...
    mse_cumulative_history, ...
    'LineWidth', 1.2);

hold on;

plot( ...
    1:num_valid, ...
    mse_window_history, ...
    'LineWidth', 1.2);

grid on;

xlabel('Processed pixel');
ylabel('MSE');

title('RTL-Matched Fixed-Point LMS MSE Convergence');

legend( ...
    'Cumulative MSE', ...
    sprintf('Moving Average MSE (%d samples)', MA_WINDOW), ...
    'Location', 'best');

hold off;

%% ------------------------------------------------------------
% WEIGHTS
% ------------------------------------------------------------

nexttile;

plot( ...
    1:num_valid, ...
    weight_history, ...
    'LineWidth', 1.0);

grid on;

xlabel('Processed pixel');
ylabel('Weight value');

title('Fixed-Point LMS Weight Convergence');

legend( ...
    'w_1','w_2','w_3','w_4','w_5', ...
    'w_6','w_7','w_8','w_9', ...
    'Location', 'eastoutside');

%% ============================================================
% FIGURE 2 - IMAGE COMPARISON
% ============================================================

figure( ...
    'Name', 'Image Comparison', ...
    'NumberTitle', 'off');

tiledlayout(1,3);

%% ------------------------------------------------------------
% CLEAN
% ------------------------------------------------------------

nexttile;

imshow(clean_img);

title('Clean Image');

%% ------------------------------------------------------------
% NOISY
% ------------------------------------------------------------

nexttile;

imshow(noisy_img);

title('Noisy Image');

%% ------------------------------------------------------------
% FILTERED
% ------------------------------------------------------------

nexttile;

imshow(filtered_img);

title('Fixed-Point Filtered Image');

%% ============================================================
% LOCAL FUNCTION
% ============================================================

function result = floor_div_pow2(value, shift)

    %
    % RTL arithmetic right shift:
    %
    %     value >>> shift
    %
    % For signed integers, this is floor(value / 2^shift).
    %
    % MATLAB integer division has different behavior for negative
    % values in some contexts, so explicitly use floor.
    %

    if shift == 0
        result = value;
    else
        result = int64( ...
            floor(double(value) / 2^shift) ...
        );
    end

end