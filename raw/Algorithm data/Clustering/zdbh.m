clc;
clear;

% Import station location data and demand forecasting data
r101 = importdata('data_stations.txt');
r102 = importdata('data_Demand forecasting.txt');

% Extract vertex coordinates and demand values
vertexs = r101(:,2:3);
node_size = r102(:,1);

% Plot the first station as a square marker
figure;
c = hot;           % Use 'hot' colormap
c = flipud(c);     % Flip colormap vertically

plot(vertexs(1,1), vertexs(1,2), 's', 'linewidth', 1, ...
     'MarkerEdgeColor', 'b', 'MarkerFaceColor', 'b', 'MarkerSize', 12);
hold on;

% Plot the rest of the stations using scatter plot with size and color based on demand
scatter(vertexs(2:79,1), vertexs(2:79,2), node_size * 4, node_size, 'filled');

% Apply the colormap and colorbar
colormap(c);  
colorbar;

% Add border around the plot
box on;

% Label each station with its ID
for i = 1:size(r101,1)
    text(vertexs(i,1), vertexs(i,2), ['   ' num2str(i-1)]);
end

% Set x-axis and y-axis range
xlim([118.0979, 118.1102]);
