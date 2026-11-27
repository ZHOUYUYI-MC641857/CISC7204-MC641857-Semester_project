data=[rmse;error2]; % Intermediate-type indicators, 0 is optimal
[m,n]=size(data);
k=size(error1,2);

% Forward transformation (positive orientation)
sum=0;
for j=1:n
 M=max(abs(data(:,j)));
for i=1:m
 data(i,j)=1-abs(data(i,j)-M)/M;
 sum=sum+data(i,j)^2;
end
end

% Standardization
data=data/sqrt(sum);

% Here each evaluation indicator is equivalent, no need to introduce weight matrix
score=zeros(m,1);
for i=1:m
 sum1=0;
 sum2=0;
for j=1:n
 z1=max(data(:,j)); % Maximum value
 z2=min(data(:,j)); % Minimum value
 sum1=sum1+(data(i,j)-z1)^2; % Distance to maximum value
 sum2=sum2+(data(i,j)-z2)^2; % Distance to minimum value
 s1=sum1^0.5;
 s2=sum2^0.5;
 score(i)=s2/(s1+s2);
end
end

% Sorting
[a,b]=sort(score);
[c,d]=sort(b);
disp(d)
k=size(error1,2);
x=linspace(1,10,k);
plot(x,error1,x,error2);