clc;
clear;

% Read data
X = readmatrix('data_dd.xlsx');

% Set the maximum number of clusters
maxK = 10;

% Initialize arrays to store SSE and silhouette values
sse = zeros(maxK, 1);
silhouette_avg = zeros(maxK, 1);

% Systematic analysis: Elbow method and Silhouette analysis
for k = 2:maxK
    [idx_tmp, C_tmp, sumd] = kmeans(X, k, 'Start', 'plus', 'Replicates', 10);  % K-Means++
    sse(k) = sum(sumd);  % Sum of Squared Errors (SSE)
    
    % Calculate silhouette scores
    s = silhouette(X, idx_tmp);
    silhouette_avg(k) = mean(s);
end

% Plot Elbow graph
figure;
plot(2:maxK, sse(2:end), '-o');
xlabel('Number of Clusters (k)');
ylabel('SSE (Sum of Squared Errors)');
title('Elbow Method for Optimal k');
grid on;

% Plot average silhouette score graph
figure;
plot(2:maxK, silhouette_avg(2:end), '-o');
xlabel('Number of Clusters (k)');
ylabel('Average Silhouette Score');
title('Silhouette Analysis for Optimal k');
grid on;

% ==== Choose the optimal k based on the two plots above ====
% For example, we select k = 4 (based on visualization),
% but in practice you should observe the "elbow" point or silhouette peak.
bestK = 4;

% Perform final clustering using the optimal k (K-Means++)
[idx, C] = kmeans(X, bestK, 'Start', 'plus', 'Replicates', 10);

% Visualize clustering results
figure;
colors = lines(bestK);  % Color scheme adapts to number of clusters

for i = 1:bestK
    plot(X(idx==i,1), X(idx==i,2), 'o', 'MarkerSize', 3, ...
         'MarkerEdgeColor', colors(i,:), 'MarkerFaceColor', colors(i,:));
    hold on;
end

% Plot cluster centers
plot(C(:,1), C(:,2), 'kx', 'MarkerSize', 10, 'LineWidth', 3);

legendStrings = arrayfun(@(k) sprintf('Cluster %d', k), 1:bestK, 'UniformOutput', false);
legendStrings{end+1} = 'Cluster Centers';
legend(legendStrings, 'Location', 'northwest');

xlabel('X');
ylabel('Y');
title(sprintf('K-Means++ Clustering Result (k = %d)', bestK));
grid on;
hold off;
