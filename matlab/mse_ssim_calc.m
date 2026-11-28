% %% 1. MSE CALCULATION - DOC FILE HEX
% clc;
% clear;
% 
% %% Nhap ten file anh
% clean_file    = input('Enter clean filename: ', 's');
% noisy_file    = input('Enter noisy filename: ', 's');
% filtered_file = input('Enter filtered filename: ', 's');
% 
% IMG_W = 256;
% IMG_H = 256;
% 
% %% ============================================================
% % DOC ANH
% % ============================================================
% 
% % Clean
% fid = fopen(clean_file, 'r');
% if fid == -1
%     error('Khong the mo file %s', clean_file);
% end
% 
% clean_data = textscan(fid, '%2x');
% fclose(fid);
% clean_data = clean_data{1};
% 
% if numel(clean_data) ~= IMG_W * IMG_H
%     error('%s khong co du %d pixel.', ...
%         clean_file, IMG_W * IMG_H);
% end
% 
% clean_img = uint8(reshape(clean_data, [IMG_W IMG_H]).');
% 
% % Noisy
% fid = fopen(noisy_file, 'r');
% if fid == -1
%     error('Khong the mo file %s', noisy_file);
% end
% 
% noisy_data = textscan(fid, '%2x');
% fclose(fid);
% noisy_data = noisy_data{1};
% 
% if numel(noisy_data) ~= IMG_W * IMG_H
%     error('%s khong co du %d pixel.', ...
%         noisy_file, IMG_W * IMG_H);
% end
% 
% noisy_img = uint8(reshape(noisy_data, [IMG_W IMG_H]).');
% 
% % Filtered
% fid = fopen(filtered_file, 'r');
% if fid == -1
%     error('Khong the mo file %s', filtered_file);
% end
% 
% filtered_data = textscan(fid, '%2x');
% fclose(fid);
% filtered_data = filtered_data{1};
% 
% if numel(filtered_data) ~= IMG_W * IMG_H
%     error('%s khong co du %d pixel.', ...
%         filtered_file, IMG_W * IMG_H);
% end
% 
% filtered_img = uint8(reshape(filtered_data, [IMG_W IMG_H]).');
% 
% %% ============================================================
% % VALID REGION
% % ============================================================
% % Chi tinh tren vung 254x254
% % Bo 1 pixel border xung quanh
% 
% clean_valid    = double(clean_img(2:end-1, 2:end-1));
% noisy_valid    = double(noisy_img(2:end-1, 2:end-1));
% filtered_valid = double(filtered_img(2:end-1, 2:end-1));
% 
% %% ============================================================
% % MSE
% % ============================================================
% 
% mse_noisy = mean( ...
%     (noisy_valid(:) - clean_valid(:)).^2);
% 
% mse_filtered = mean( ...
%     (filtered_valid(:) - clean_valid(:)).^2);
% 
% %% ============================================================
% % RMSE
% % ============================================================
% 
% rmse_noisy = sqrt(mse_noisy);
% rmse_filtered = sqrt(mse_filtered);
% 
% %% ============================================================
% % MSE REDUCTION
% % ============================================================
% 
% mse_reduction = ...
%     (mse_noisy - mse_filtered) / mse_noisy * 100;
% 
% %% ============================================================
% % DISPLAY
% % ============================================================
% 
% fprintf('\n');
% fprintf('============================================================\n');
% fprintf('MSE COMPARISON - VALID REGION 254x254\n');
% fprintf('============================================================\n');
% 
% fprintf('\nNoisy vs Clean:\n');
% fprintf('MSE  = %.12e\n', mse_noisy);
% fprintf('RMSE = %.12e\n', rmse_noisy);
% 
% fprintf('\nFiltered vs Clean:\n');
% fprintf('MSE  = %.12e\n', mse_filtered);
% fprintf('RMSE = %.12e\n', rmse_filtered);
% 
% fprintf('\nMSE improvement:\n');
% fprintf('Reduction = %.2f %%\n', mse_reduction);
% 
% fprintf('\n============================================================\n');




% %% 2. MSE CALCULATION - DOC FILE ANH
% clc;
% clear;
% 
% %% Nhap ten file anh
% clean_file    = input('Enter clean filename: ', 's');
% noisy_file    = input('Enter noisy filename: ', 's');
% filtered_file = input('Enter filtered filename: ', 's');
% 
% IMG_W = 256;
% IMG_H = 256;
% 
% %% ============================================================
% % DOC ANH
% % ============================================================
% 
% % Clean
% clean_img = imread(clean_file);
% 
% % Neu anh RGB -> grayscale
% if size(clean_img, 3) == 3
%     clean_img = rgb2gray(clean_img);
% end
% 
% if ~isequal(size(clean_img), [IMG_H IMG_W])
%     error('%s khong phai anh 256x256.', clean_file);
% end
% 
% 
% % Noisy
% noisy_img = imread(noisy_file);
% 
% % Neu anh RGB -> grayscale
% if size(noisy_img, 3) == 3
%     noisy_img = rgb2gray(noisy_img);
% end
% 
% 
% % Filtered
% filtered_img = imread(filtered_file);
% 
% % Neu anh RGB -> grayscale
% if size(filtered_img, 3) == 3
%     filtered_img = rgb2gray(filtered_img);
% end
% 
% %% ============================================================
% % VALID REGION
% % ============================================================
% 
% % Chuyen sang double
% clean_img    = double(clean_img);
% noisy_img    = double(noisy_img);
% filtered_img = double(filtered_img);
% 
% % Neu anh 256x256 -> cat thanh vung valid 254x254
% if isequal(size(clean_img), [256 256])
%     clean_valid = clean_img(2:end-1, 2:end-1);
% else
%     clean_valid = clean_img;
% end
% 
% if isequal(size(noisy_img), [256 256])
%     noisy_valid = noisy_img(2:end-1, 2:end-1);
% else
%     noisy_valid = noisy_img;
% end
% 
% if isequal(size(filtered_img), [256 256])
%     filtered_valid = filtered_img(2:end-1, 2:end-1);
% else
%     filtered_valid = filtered_img;
% end
% 
% % Kiem tra cuoi cung: ca 3 phai cung kich thuoc
% if ~isequal(size(clean_valid), size(noisy_valid)) || ...
%         ~isequal(size(clean_valid), size(filtered_valid))
%     error('Ba anh khong co cung kich thuoc sau khi xu ly.');
% end
% 
% %% ============================================================
% % MSE
% % ============================================================
% 
% mse_noisy = mean( ...
%     (noisy_valid(:) - clean_valid(:)).^2);
% 
% mse_filtered = mean( ...
%     (filtered_valid(:) - clean_valid(:)).^2);
% 
% %% ============================================================
% % RMSE
% % ============================================================
% 
% rmse_noisy = sqrt(mse_noisy);
% rmse_filtered = sqrt(mse_filtered);
% 
% %% ============================================================
% % MSE REDUCTION
% % ============================================================
% 
% mse_reduction = ...
%     (mse_noisy - mse_filtered) / mse_noisy * 100;
% 
% %% ============================================================
% % DISPLAY
% % ============================================================
% 
% fprintf('\n');
% fprintf('============================================================\n');
% fprintf('MSE COMPARISON - VALID REGION 254x254\n');
% fprintf('============================================================\n');
% 
% fprintf('\nNoisy vs Clean:\n');
% fprintf('MSE  = %.12e\n', mse_noisy);
% fprintf('RMSE = %.12e\n', rmse_noisy);
% 
% fprintf('\nFiltered vs Clean:\n');
% fprintf('MSE  = %.12e\n', mse_filtered);
% fprintf('RMSE = %.12e\n', rmse_filtered);
% 
% fprintf('\nMSE improvement:\n');
% fprintf('Reduction = %.2f %%\n', mse_reduction);
% 
% fprintf('\n============================================================\n');




%% 3. SSIM CALCULATION - DOC FILE ANH
clc;
clear;

%% Nhap ten file anh
clean_file    = input('Enter clean filename: ', 's');
noisy_file    = input('Enter noisy filename: ', 's');
filtered_file = input('Enter filtered filename: ', 's');

%% Doc anh
clean_img    = imread(clean_file);
noisy_img    = imread(noisy_file);
filtered_img = imread(filtered_file);

%% Chuyen sang grayscale neu la anh RGB
if size(clean_img, 3) == 3
    clean_img = rgb2gray(clean_img);
end

if size(noisy_img, 3) == 3
    noisy_img = rgb2gray(noisy_img);
end

if size(filtered_img, 3) == 3
    filtered_img = rgb2gray(filtered_img);
end

%% Kiem tra kich thuoc
if ~isequal(size(clean_img), size(noisy_img))
    error('Anh sach va anh nhieu khong cung kich thuoc.');
end

if ~isequal(size(clean_img), size(filtered_img))
    error('Anh sach va anh loc khong cung kich thuoc.');
end

%% Tinh SSIM
ssim_noisy    = ssim(noisy_img, clean_img);
ssim_filtered = ssim(filtered_img, clean_img);

%% In ket qua
fprintf('\n========== SSIM ==========\n');
fprintf('Clean vs Noisy    : %.6f\n', ssim_noisy);
fprintf('Clean vs Filtered : %.6f\n', ssim_filtered);

%% Tinh phan tram cai thien (tham khao)
improvement = (ssim_filtered - ssim_noisy) / (1 - ssim_noisy) * 100;

fprintf('SSIM improvement  : %.2f %%\n', improvement);
fprintf('==========================\n');