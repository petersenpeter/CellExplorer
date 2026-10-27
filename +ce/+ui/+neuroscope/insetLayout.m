function boxes=insetLayout(bounds,sizes)
%INSETLAYOUT Pack active overlays from the upper right without overlap.
% Sizes are requested pixel widths/heights; a crowded viewport shrinks cells.
validateattributes(bounds,{'numeric'},{'real','finite','numel',4});
validateattributes(sizes,{'numeric'},{'real','finite','ncols',2,'positive'});
n=size(sizes,1); boxes=zeros(n,4); if n==0, return; end
w=max(1,bounds(3)); h=max(1,bounds(4));
columns=min(n,max(1,ceil(sqrt(n*w/h)))); rows=ceil(n/columns);
if n==1, columns=1; rows=1; end
gap=min(8,min(w/(2*(columns+1)),h/(2*(rows+1))));
cellWidth=(w-(columns+1)*gap)/columns; cellHeight=(h-(rows+1)*gap)/rows;
for k=1:n
    column=mod(k-1,columns); row=floor((k-1)/columns);
    width=min(sizes(k,1),cellWidth); height=min(sizes(k,2),cellHeight);
    boxes(k,:)=[bounds(1)+w-gap-column*(cellWidth+gap)-width, ...
        bounds(2)+h-gap-row*(cellHeight+gap)-height,width,height];
end
end
