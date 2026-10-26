function height=fitScrollingStack(stack,scroller,heights,minimums)
%FITSCROLLINGSTACK Derive the scroll extent from fixed/flexible section sizes.
if nargin<3, heights=stack.Heights; end
if nargin<4, minimums=stack.MinimumHeights; end
height=sum(max(max(heights,0),minimums))+2*stack.Padding+ ...
    max(0,numel(heights)-1)*stack.Spacing;
scroller.MinimumHeights=max(1,height);
end
