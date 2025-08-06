// Width of the border and of the lines that compose the rectangles
int borderWidth = 5;
// Canvas dimensions - 扩大画布以容纳两个图
int maxWidth = 1400; // 扩大为原来的两倍
int maxHeight = 700;
int originalWidth = 700; // 原始画布宽度

int minDistanceBetweenLines = 60;

// Probability that the rect becomes unsplittable
float stopProbability = 20; 
// Amount of which the probability to stop splitting rectangles icnreases after each iteration
float stopProbabilityIncrease = 10;

// Useless probably
IntRange lineOffset = new IntRange(round((float)(originalWidth) * 0.1), round((float)(originalWidth) * 0.5));

// Range of horizontal lines to be drawn per rectangle
IntRange nHorizontalLines = new IntRange(0, 4);
// Range of vertical lines to be drawn per rectangle
IntRange nVerticalLines = new IntRange(0, 4);
// Number of iterations of the splitting algorithm
IntRange nIterations = new IntRange(1, 5);

// Probability that if a rectangle is horizontal, it will be split vertically
int perpProbability = 70;

// Colors
color white = color(255, 255, 255);

// Putting white twice so I have more chances to pick it
color colors[] = {white};

// The rectangles you have at the moment
ArrayList<Rect> currentRects = new ArrayList();
// The rectangles that have been drawn during the current iteration
ArrayList<Rect> addedRects = new ArrayList();

ArrayList<Rect> toDraw = new ArrayList();

// 存储相邻关系及边长
ArrayList<Edge> adjacencyEdges = new ArrayList();
// 存储原始图中的共享边信息
ArrayList<SharedEdge> sharedEdges = new ArrayList();

// Next time a rectangle will be drawn (this is just to show the drawing sequence)
int nextDrawTime = millis();
float textureIntensity = 0.2f;

void setup() {
    // Initializing the seed
    randomSeed(System.currentTimeMillis());
    // 创建更宽的画布以容纳两个图
    size(1400, 700);

    // 绘制分隔线
    stroke(0);
    line(originalWidth, 0, originalWidth, maxHeight);
    noStroke();

    // Painting the canvas pink for debug
    fill(248, 0, 248);
    rect(0, 0, originalWidth, maxHeight);
    frameRate(2);

    noStroke();

    print("-------------------------------------GENERATING-------------------------------\n\n");
    drawBorder();

    // Adding the first rect with label "0"
    currentRects.add(new Rect(borderWidth, borderWidth, originalWidth - 2*borderWidth, maxHeight - 2*borderWidth, "0"));
    // Generating the rest
    mondrian();
    
    // 找出矩形间的相邻关系
    findAdjacentRectangles();
    
    // 绘制关系图
    drawGraph();
    
    // 在左侧图上标注共享边长度
    drawSharedEdgeLengths();
}

float clamp(float min, float max, float v) {
    return min(max(min, v), max);
}

void drawBorder() {
    fill(0);

    // Drawing borders
    rect(0, 0, borderWidth, maxHeight);
    rect(0, 0, originalWidth, borderWidth);
    rect(originalWidth - borderWidth, 0, borderWidth, maxHeight);
    rect(0, maxHeight - borderWidth, originalWidth, borderWidth);

    noStroke();
}

void mondrian() {
    int actualIter = nIterations.get();
    // Iterating on the rectangles
    for (int i=0; i<actualIter; i++) {
        // Clearing the added rects list
        addedRects = new ArrayList<Rect>();

        // Randomly creating smaller rectangles from the bigger ones
        for (int j=0; j<currentRects.size(); j++) {
            // Getting the current rect
            Rect currRect = currentRects.get(j);

            // If I can split the rectangle
            if (currRect.canDraw()) {
                // I split the rectangle. The chances that it'll be splitted horizontally are higher
                // if it's a vertical rectangle and viceversa.
                float rectRatio = clamp(0.33, 3, currRect.getRatio());

                // Rect is horizontal
                if (rectRatio > 1) {
                    float hProb = perpProbability + lerp(0, (100 - perpProbability), (rectRatio - 1) / 2);

                    if (random(0, 100) < hProb) {
                        // Split horizontally
                        addedRects.addAll(splitVertically(currRect, nHorizontalLines.get()));
                    }
                    else {
                        // Split vertically
                        addedRects.addAll(splitHorizontally(currRect, nVerticalLines.get()));
                    }
                }
                // Rect is vertical
                else if (rectRatio < 1) {
                    float vProb = perpProbability + lerp(0, (100 - perpProbability), (rectRatio - 0.33) / 0.77);

                    if (random(0, 100) < vProb) {
                        // Split vertically
                        addedRects.addAll(splitHorizontally(currRect, nVerticalLines.get()));
                    }
                    else {
                        // Split horizontally
                        addedRects.addAll(splitVertically(currRect, nHorizontalLines.get()));
                    }
                }
                else {
                    float hProb = random(0, 100);

                    if (hProb < 50) {
                        // Split horizontally
                        addedRects.addAll(splitHorizontally(currRect, nHorizontalLines.get()));
                    }
                    else {
                        // Split vertically
                        addedRects.addAll(splitVertically(currRect, nHorizontalLines.get()));
                    }
                }

                for (int k=0; k<addedRects.size(); k++) {
                    // There's a chance the generated rects won't be splittable anymore
                    if (stopProbability > random(0, 100)) {
                        addedRects.get(k).disable();
                    }
                }
            } else {
                // 如果矩形停止分割，保留原来的标签，加入到新的矩形列表
                addedRects.add(currRect);
            }
        }

        toDraw.addAll(currentRects);
        currentRects = new ArrayList<Rect>();
        currentRects.addAll(addedRects);

        stopProbability += stopProbabilityIncrease;
        // Reducing the max number of drawable lines as rects get smaller
        nHorizontalLines.setMax(nHorizontalLines.getMax() - 1);
        nVerticalLines.setMax(nVerticalLines.getMax() - 1);
    }
    
    // 绘制所有最终矩形的标签
    for (Rect rect : currentRects) {
        drawLabel(rect);
    }
}

ArrayList<Rect> splitHorizontally(Rect toSplit, int nLines) {
    ArrayList<Rect> ret = new ArrayList<Rect>();

    if (nLines <= 0) {
        // 如果不需要分割，返回原矩形
        ret.add(toSplit);
        fillRect(toSplit.getStartX(), toSplit.getStartY(), toSplit.getWidth(), toSplit.getHeight(), -1);
        return ret;
    }

    int lineDistance;
    int currentY = toSplit.getStartY();
    int remainingHeight = toSplit.getHeight();
    int minSpaceNeeded = minDistanceBetweenLines * (nLines + 1) + borderWidth * nLines;
    
    // 检查是否有足够空间分割
    if (toSplit.getHeight() < minSpaceNeeded) {
        // 空间不足，返回原矩形
        ret.add(toSplit);
        fillRect(toSplit.getStartX(), toSplit.getStartY(), toSplit.getWidth(), toSplit.getHeight(), -1);
        return ret;
    }

    // 获取原矩形标签作为前缀
    String labelPrefix = toSplit.getLabel();
    
    for (int i=0; i<nLines; i++) {
        // 确保每个分割都至少留出后续所需的最小空间
        int maxPossibleDistance = remainingHeight - ((nLines-i) * minDistanceBetweenLines) - ((nLines-i) * borderWidth);
        lineDistance = (int)random(minDistanceBetweenLines, maxPossibleDistance);
        
        // 创建新标签
        String newLabel = labelPrefix + "-" + (i+1);
        if (labelPrefix.equals("0")) {
            // 第一轮分割，直接用数字
            newLabel = String.valueOf(i+1);
        }
        
        // 添加新矩形
        Rect newRect = new Rect(toSplit.getStartX(), currentY, toSplit.getWidth(), lineDistance, newLabel);
        ret.add(newRect);
        fillRect(toSplit.getStartX(), currentY, toSplit.getWidth(), lineDistance, -1);

        // 更新位置和剩余高度
        currentY += lineDistance;
        remainingHeight -= (lineDistance + borderWidth);
        
        // 绘制线条
        fillRect(toSplit.getStartX(), currentY, toSplit.getWidth(), borderWidth, color(0,0,0));
        currentY += borderWidth;
    }
    
    // 添加最后一个矩形（使用剩余空间）
    if (remainingHeight > 0) {
        String newLabel = labelPrefix + "-" + (nLines+1);
        if (labelPrefix.equals("0")) {
            // 第一轮分割，直接用数字
            newLabel = String.valueOf(nLines+1);
        }
        
        Rect newRect = new Rect(toSplit.getStartX(), currentY, toSplit.getWidth(), remainingHeight, newLabel);
        ret.add(newRect);
        fillRect(toSplit.getStartX(), currentY, toSplit.getWidth(), remainingHeight, -1);
    }

    return ret;
}

ArrayList<Rect> splitVertically(Rect toSplit, int nLines) {
    ArrayList<Rect> ret = new ArrayList<Rect>();

    if (nLines <= 0) {
        // 如果不需要分割，返回原矩形
        ret.add(toSplit);
        fillRect(toSplit.getStartX(), toSplit.getStartY(), toSplit.getWidth(), toSplit.getHeight(), -1);
        return ret;
    }

    int lineDistance;
    int currentX = toSplit.getStartX();
    int remainingWidth = toSplit.getWidth();
    int minSpaceNeeded = minDistanceBetweenLines * (nLines + 1) + borderWidth * nLines;
    
    // 检查是否有足够空间分割
    if (toSplit.getWidth() < minSpaceNeeded) {
        // 空间不足，返回原矩形
        ret.add(toSplit);
        fillRect(toSplit.getStartX(), toSplit.getStartY(), toSplit.getWidth(), toSplit.getHeight(), -1);
        return ret;
    }

    // 获取原矩形标签作为前缀
    String labelPrefix = toSplit.getLabel();
    
    for (int i=0; i<nLines; i++) {
        // 确保每个分割都至少留出后续所需的最小空间
        int maxPossibleDistance = remainingWidth - ((nLines-i) * minDistanceBetweenLines) - ((nLines-i) * borderWidth);
        lineDistance = (int)random(minDistanceBetweenLines, maxPossibleDistance);
        
        // 创建新标签
        String newLabel = labelPrefix + "-" + (i+1);
        if (labelPrefix.equals("0")) {
            // 第一轮分割，直接用数字
            newLabel = String.valueOf(i+1);
        }
        
        // 添加新矩形
        Rect newRect = new Rect(currentX, toSplit.getStartY(), lineDistance, toSplit.getHeight(), newLabel);
        ret.add(newRect);
        fillRect(currentX, toSplit.getStartY(), lineDistance, toSplit.getHeight(), -1);
        
        // 更新位置和剩余宽度
        currentX += lineDistance;
        remainingWidth -= (lineDistance + borderWidth);
        
        // 绘制线条
        fillRect(currentX, toSplit.getStartY(), borderWidth, toSplit.getHeight(), color(0,0,0));
        currentX += borderWidth;
    }
    
    // 添加最后一个矩形（使用剩余空间）
    if (remainingWidth > 0) {
        String newLabel = labelPrefix + "-" + (nLines+1);
        if (labelPrefix.equals("0")) {
            // 第一轮分割，直接用数字
            newLabel = String.valueOf(nLines+1);
        }
        
        Rect newRect = new Rect(currentX, toSplit.getStartY(), remainingWidth, toSplit.getHeight(), newLabel);
        ret.add(newRect);
        fillRect(currentX, toSplit.getStartY(), remainingWidth, toSplit.getHeight(), -1);
    }

    return ret;
}

void drawLabel(Rect rect) {
    // 设置文本属性
    fill(0);
    textAlign(CENTER, CENTER);
    textSize(16);
    
    // 计算矩形中心点
    int centerX = rect.getStartX() + rect.getWidth() / 2;
    int centerY = rect.getStartY() + rect.getHeight() / 2;
    
    // 绘制标签
    text(rect.getLabel(), centerX, centerY);
}

void fillRect(int startX, int startY, int width, int height, color c) {
    if (c == -1) {
        c = colors[round(random(0, colors.length - 1))];
    }

    fill(c);
    rect(startX, startY, width, height);
    noStroke();
}

// 检测相邻矩形
void findAdjacentRectangles() {
    adjacencyEdges = new ArrayList<Edge>();
    sharedEdges = new ArrayList<SharedEdge>();
    
    // 对每一对矩形检查它们是否相邻
    for (int i = 0; i < currentRects.size(); i++) {
        Rect rect1 = currentRects.get(i);
        
        for (int j = i + 1; j < currentRects.size(); j++) {
            Rect rect2 = currentRects.get(j);
            
            // 检查两个矩形是否相邻，并计算共享边信息
            SharedEdge sharedEdge = calculateSharedEdgeInfo(rect1, rect2);
            if (sharedEdge != null) {
                // 如果相邻，添加到对应列表
                adjacencyEdges.add(new Edge(rect1.getLabel(), rect2.getLabel(), sharedEdge.length));
                sharedEdges.add(sharedEdge);
            }
        }
    }
}

// 计算两个矩形共享边的信息（位置、长度和方向）
SharedEdge calculateSharedEdgeInfo(Rect r1, Rect r2) {
    // 检查水平方向相邻 - r1在r2左侧
    if ((r1.getStartX() + r1.getWidth() + borderWidth == r2.getStartX()) && 
        overlapVertical(r1, r2)) {
        // 计算垂直方向重叠部分的长度和位置
        int overlapStart = max(r1.getStartY(), r2.getStartY());
        int overlapEnd = min(r1.getStartY() + r1.getHeight(), r2.getStartY() + r2.getHeight());
        int length = overlapEnd - overlapStart;
        
        // 创建共享边信息
        return new SharedEdge(
            r1.getLabel(), r2.getLabel(),
            r2.getStartX(), overlapStart,
            r2.getStartX(), overlapEnd,
            length, true);
    }
    
    // 检查水平方向相邻 - r2在r1左侧
    if ((r2.getStartX() + r2.getWidth() + borderWidth == r1.getStartX()) && 
        overlapVertical(r1, r2)) {
        // 计算垂直方向重叠部分的长度和位置
        int overlapStart = max(r1.getStartY(), r2.getStartY());
        int overlapEnd = min(r1.getStartY() + r1.getHeight(), r2.getStartY() + r2.getHeight());
        int length = overlapEnd - overlapStart;
        
        // 创建共享边信息
        return new SharedEdge(
            r1.getLabel(), r2.getLabel(),
            r1.getStartX(), overlapStart,
            r1.getStartX(), overlapEnd,
            length, true);
    }
    
    // 检查垂直方向相邻 - r1在r2上方
    if ((r1.getStartY() + r1.getHeight() + borderWidth == r2.getStartY()) && 
        overlapHorizontal(r1, r2)) {
        // 计算水平方向重叠部分的长度和位置
        int overlapStart = max(r1.getStartX(), r2.getStartX());
        int overlapEnd = min(r1.getStartX() + r1.getWidth(), r2.getStartX() + r2.getWidth());
        int length = overlapEnd - overlapStart;
        
        // 创建共享边信息
        return new SharedEdge(
            r1.getLabel(), r2.getLabel(),
            overlapStart, r2.getStartY(),
            overlapEnd, r2.getStartY(),
            length, false);
    }
    
    // 检查垂直方向相邻 - r2在r1上方
    if ((r2.getStartY() + r2.getHeight() + borderWidth == r1.getStartY()) && 
        overlapHorizontal(r1, r2)) {
        // 计算水平方向重叠部分的长度和位置
        int overlapStart = max(r1.getStartX(), r2.getStartX());
        int overlapEnd = min(r1.getStartX() + r1.getWidth(), r2.getStartX() + r2.getWidth());
        int length = overlapEnd - overlapStart;
        
        // 创建共享边信息
        return new SharedEdge(
            r1.getLabel(), r2.getLabel(),
            overlapStart, r1.getStartY(),
            overlapEnd, r1.getStartY(),
            length, false);
    }
    
    // 如果不相邻，返回null
    return null;
}

// 判断两个矩形是否相邻
boolean areAdjacent(Rect r1, Rect r2) {
    // 检查水平方向相邻 - r1在r2左侧
    boolean horizontalAdjacent1 = (r1.getStartX() + r1.getWidth() + borderWidth == r2.getStartX()) && 
                                 overlapVertical(r1, r2);
    
    // 检查水平方向相邻 - r2在r1左侧
    boolean horizontalAdjacent2 = (r2.getStartX() + r2.getWidth() + borderWidth == r1.getStartX()) && 
                                 overlapVertical(r1, r2);
    
    // 检查垂直方向相邻 - r1在r2上方
    boolean verticalAdjacent1 = (r1.getStartY() + r1.getHeight() + borderWidth == r2.getStartY()) && 
                               overlapHorizontal(r1, r2);
    
    // 检查垂直方向相邻 - r2在r1上方
    boolean verticalAdjacent2 = (r2.getStartY() + r2.getHeight() + borderWidth == r1.getStartY()) && 
                               overlapHorizontal(r1, r2);
    
    return horizontalAdjacent1 || horizontalAdjacent2 || verticalAdjacent1 || verticalAdjacent2;
}

// 检查两个矩形是否在垂直方向上有重叠
boolean overlapVertical(Rect r1, Rect r2) {
    return (r1.getStartY() < r2.getStartY() + r2.getHeight() && 
            r1.getStartY() + r1.getHeight() > r2.getStartY());
}

// 检查两个矩形是否在水平方向上有重叠
boolean overlapHorizontal(Rect r1, Rect r2) {
    return (r1.getStartX() < r2.getStartX() + r2.getWidth() && 
            r1.getStartX() + r1.getWidth() > r2.getStartX());
}

// 在左侧蒙德里安图上绘制共享边长度标注
void drawSharedEdgeLengths() {
    fill(0,0,255); // 设置文本颜色为深蓝色
    textSize(10);
    
    for (SharedEdge edge : sharedEdges) {
        // 计算边的中点
        float midX = (edge.x1 + edge.x2) / 2;
        float midY = (edge.y1 + edge.y2) / 2;
        
        // 设置文本样式
        textAlign(CENTER, TOP);
        
        // 计算边长度占原始画布的比例（0-1之间）
        float normalizedLength = edge.length / (float)originalWidth;
        // 格式化为最多3位小数
        String lengthText = nf(normalizedLength, 0, 2);
        
        // 根据边的方向决定文本位置和旋转
        if (edge.isVertical) {
            // 垂直边，文本水平放置在边旁边
            pushMatrix();
            translate(midX + 11, midY);  // 偏移一些，避免与边重叠
            text(lengthText, 0, 0);
            popMatrix();
        } else {
            // 水平边，文本垂直放置在边下方
            pushMatrix();
            translate(midX, midY + 10);  // 偏移一些，避免与边重叠
            text(lengthText, 0, 0);
            popMatrix();
        }
    }
}

// 绘制关系图
void drawGraph() {
    // 设置背景
    fill(255);
    rect(originalWidth, 0, originalWidth, maxHeight);
    
    // 使用改进的力导向算法计算节点位置
    HashMap<String, PVector> nodePositions = calculateNodePositions();
    
    // 绘制边（先画边，再画节点，这样节点会覆盖边）
    stroke(0);
    strokeWeight(1.5);
    for (Edge edge : adjacencyEdges) {
        PVector pos1 = nodePositions.get(edge.node1);
        PVector pos2 = nodePositions.get(edge.node2);
        line(pos1.x, pos1.y, pos2.x, pos2.y);
        
        // 绘制边长度标注
        drawEdgeLength(edge, pos1, pos2);
    }
    noStroke();
    
    // 绘制节点
    float nodeRadius = 25; // 节点半径
    for (Rect rect : currentRects) {
        String label = rect.getLabel();
        PVector pos = nodePositions.get(label);
        
        // 绘制节点圆形
        fill(white);
        stroke(0);
        strokeWeight(2);
        ellipse(pos.x, pos.y, nodeRadius*2, nodeRadius*2);
        
        // 绘制节点标签
        fill(0);
        textAlign(CENTER, CENTER);
        textSize(14);
        text(label, pos.x, pos.y);
    }
    noStroke();
}

// 绘制边长度标注
void drawEdgeLength(Edge edge, PVector pos1, PVector pos2) {
    // 计算边的中点
    float midX = (pos1.x + pos2.x) / 2;
    float midY = (pos1.y + pos2.y) / 2;
    
    // 计算边的方向
    PVector dir = PVector.sub(pos2, pos1);
    float angle = atan2(dir.y, dir.x);
    
    // 在边的一侧绘制长度标注，偏移量适中
    float offsetDist = 12;  // 标注到边的垂直距离
    float offsetX = -sin(angle) * offsetDist;
    float offsetY = cos(angle) * offsetDist;
    
    // 计算边长度占原始画布的比例（0-1之间）
    float normalizedLength = edge.length / (float)originalWidth;
    // 格式化为最多2位小数
    String lengthText = nf(normalizedLength, 0, 2);
    
    // 设置文本样式
    fill(0, 0, 255); // 深蓝色文本
    textSize(12);
    
    // 保存当前变换矩阵
    pushMatrix();
    
    // 移动到文本位置
    translate(midX + offsetX, midY + offsetY);
    
    // 旋转文本以与边平行
    if (angle > HALF_PI || angle < -HALF_PI) {
        // 如果边的角度使文本倒置，则调整旋转角度使文本正立
        rotate(angle + PI);
    } else {
        rotate(angle);
    }
    
    // 绘制边长
    textAlign(CENTER, CENTER);
    text(lengthText, 0, 0);
    
    // 恢复变换矩阵
    popMatrix();
}

// 使用改进的力导向算法计算节点位置
HashMap<String, PVector> calculateNodePositions() {
    HashMap<String, PVector> positions = new HashMap<String, PVector>();
    HashMap<String, PVector> velocities = new HashMap<String, PVector>();
    
    // 初始化随机位置，但使用更好的初始分布
    int nodeCount = currentRects.size();
    float radius = min(originalWidth, maxHeight) * 0.35; // 初始分布在一个圆上
    float angleStep = TWO_PI / nodeCount;
    float centerX = originalWidth + (maxWidth - originalWidth) / 2;
    float centerY = maxHeight / 2;
    
    int i = 0;
    for (Rect rect : currentRects) {
        String label = rect.getLabel();
        // 将节点初始分布在一个圆上
        float angle = angleStep * i;
        float x = centerX + cos(angle) * radius;
        float y = centerY + sin(angle) * radius;
        positions.put(label, new PVector(x, y));
        velocities.put(label, new PVector(0, 0));
        i++;
    }
    
    // 模拟力导向参数调整
    float repulsion = 8000;  // 节点之间的排斥力，增大以减少节点重叠
    float springLength = 150;  // 理想的边长度，增大以增加节点间距
    float springConstant = 0.03;  // 弹簧常数
    float damping = 0.9;  // 阻尼因子
    float nodeRadius = 30;  // 节点半径，用于计算节点间最小距离
    
    // 增加迭代次数来获得更好的布局
    for (int iteration = 0; iteration < 300; iteration++) {
        // 计算排斥力（所有节点对之间）
        for (i = 0; i < currentRects.size(); i++) {
            String label1 = currentRects.get(i).getLabel();
            PVector pos1 = positions.get(label1);
            PVector vel1 = velocities.get(label1);
            
            for (int j = 0; j < currentRects.size(); j++) {
                if (i == j) continue;
                
                String label2 = currentRects.get(j).getLabel();
                PVector pos2 = positions.get(label2);
                
                // 计算方向向量和距离
                PVector direction = PVector.sub(pos1, pos2);
                float distance = direction.mag();
                
                // 防止节点过于接近，确保最小距离为节点直径
                if (distance < nodeRadius * 2) {
                    distance = nodeRadius * 2;
                    
                    // 如果节点几乎重叠，给一个小的随机移动
                    if (direction.mag() < 0.1) {
                        direction = new PVector(random(-1, 1), random(-1, 1));
                    }
                }
                
                // 标准化方向向量
                direction.normalize();
                
                // 计算排斥力
                float force = repulsion / (distance * distance);
                direction.mult(force);
                
                // 应用力
                vel1.add(direction);
            }
        }
        
        // 计算弹簧力（相邻节点之间）
        for (Edge edge : adjacencyEdges) {
            PVector pos1 = positions.get(edge.node1);
            PVector pos2 = positions.get(edge.node2);
            
            PVector vel1 = velocities.get(edge.node1);
            PVector vel2 = velocities.get(edge.node2);
            
            // 计算方向向量和距离
            PVector direction = PVector.sub(pos2, pos1);
            float distance = direction.mag();
            
            // 防止除以0
            if (distance < 0.1) distance = 0.1;
            
            // 标准化方向向量
            direction.normalize();
            
            // 计算弹簧力
            float force = springConstant * (distance - springLength);
            direction.mult(force);
            
            // 应用力
            vel1.add(direction);
            vel2.sub(direction);
        }
        
        // 更新位置并应用边界约束
        for (Rect rect : currentRects) {
            String label = rect.getLabel();
            PVector pos = positions.get(label);
            PVector vel = velocities.get(label);
            
            // 应用阻尼
            vel.mult(damping);
            
            // 更新位置
            pos.add(vel);
            
            // 边界约束，增加边距防止节点靠近边界
            pos.x = constrain(pos.x, originalWidth + nodeRadius*1.5, maxWidth - nodeRadius*1.5);
            pos.y = constrain(pos.y, nodeRadius*1.5, maxHeight - nodeRadius*1.5);
        }
        
        // 在后期迭代减小运动速度，以帮助布局稳定
        if (iteration > 200) {
            for (Rect rect : currentRects) {
                String label = rect.getLabel();
                PVector vel = velocities.get(label);
                vel.mult(0.9);
            }
        }
    }
    
    // 边缘避免检测 - 检查每条边是否经过非端点节点
    // 这个功能很复杂，需要多次迭代来解决
    for (int iter = 0; iter < 50; iter++) {
        boolean improved = false;
        
        // 对每条边检查
        for (Edge edge : adjacencyEdges) {
            PVector pos1 = positions.get(edge.node1);
            PVector pos2 = positions.get(edge.node2);
            
            // 对所有非端点节点检查
            for (Rect rect : currentRects) {
                String label = rect.getLabel();
                if (label.equals(edge.node1) || label.equals(edge.node2)) continue;
                
                PVector pos = positions.get(label);
                
                // 计算节点到边的距离
                float dist = pointToLineDistance(pos.x, pos.y, pos1.x, pos1.y, pos2.x, pos2.y);
                
                // 如果节点太靠近边，施加额外的排斥力
                if (dist < nodeRadius * 1.5) {
                    // 计算从边到节点的向量
                    PVector edgeToNode = getPerpendicularVector(pos, pos1, pos2);
                    edgeToNode.normalize();
                    edgeToNode.mult(nodeRadius * 1.8 - dist); // 移动距离
                    
                    // 移动这个节点远离边
                    pos.add(edgeToNode);
                    
                    // 边界检查
                    pos.x = constrain(pos.x, originalWidth + nodeRadius*1.5, maxWidth - nodeRadius*1.5);
                    pos.y = constrain(pos.y, nodeRadius*1.5, maxHeight - nodeRadius*1.5);
                    
                    improved = true;
                }
            }
        }
        
        // 如果没有节点需要调整，提前结束
        if (!improved) break;
    }
    
    return positions;
}

// 计算点到线段的距离
float pointToLineDistance(float x, float y, float x1, float y1, float x2, float y2) {
    float A = x - x1;
    float B = y - y1;
    float C = x2 - x1;
    float D = y2 - y1;
    
    float dot = A * C + B * D;
    float len_sq = C * C + D * D;
    float param = dot / len_sq;
    
    float xx, yy;
    
    // 检查是否投影点在线段内
    if (param < 0) {
        xx = x1;
        yy = y1;
    } else if (param > 1) {
        xx = x2;
        yy = y2;
    } else {
        xx = x1 + param * C;
        yy = y1 + param * D;
    }
    
    float dx = x - xx;
    float dy = y - yy;
    
    return sqrt(dx * dx + dy * dy);
}

// 获取从边到节点的垂直向量
PVector getPerpendicularVector(PVector nodePos, PVector lineStart, PVector lineEnd) {
    PVector line = PVector.sub(lineEnd, lineStart);
    
    // 计算点到线段的投影点
    float t = ((nodePos.x - lineStart.x) * line.x + (nodePos.y - lineStart.y) * line.y) / line.magSq();
    t = constrain(t, 0, 1);
    
    PVector projection = new PVector(
        lineStart.x + t * line.x,
        lineStart.y + t * line.y
    );
    
    // 从投影点到节点的向量就是垂直向量
    return PVector.sub(nodePos, projection);
}

// Range class, utility to generate random integers between min and max
class IntRange {
    private int min;
    private int max;

    public IntRange(int min, int max) {
        this.min = min;
        this.max = max;
    }

    public void setMin(int min) {
        this.min = min;
    }

    public void setMax(int max) {
        this.max = max;
    }

    public int getMax() {
        return max;
    }

    public int get() {
        return round(random(min, max));
    }
}

// Rectangle class, contains useful info and tells whether or not it's possible to split it
class Rect {
    private int startX;
    private int startY;
    private int rectWidth;
    private int rectHeight;
    private boolean stopDrawing;
    private String label;

    public Rect() {
        startX = -1;
        startY = -1;
        rectWidth = -1;
        rectHeight = -1;
        stopDrawing = false;
        label = "0";
    }

    public Rect(int startX, int startY, int rectWidth, int rectHeight) {
        this.startX = startX;
        this.startY = startY;
        this.rectWidth = rectWidth;
        this.rectHeight = rectHeight;
        this.stopDrawing = false;
        this.label = "0";
    }
    
    public Rect(int startX, int startY, int rectWidth, int rectHeight, String label) {
        this.startX = startX;
        this.startY = startY;
        this.rectWidth = rectWidth;
        this.rectHeight = rectHeight;
        this.stopDrawing = false;
        this.label = label;
    }

    public Rect(Rect clone) {
        startX = clone.getStartX();
        startY = clone.getStartY();
        rectWidth = clone.getWidth();
        rectHeight = clone.getHeight();
        this.label = clone.getLabel();
    }

    public boolean canDraw() {
        return !stopDrawing;
    }

    public void disable() {
        stopDrawing = true;
    }

    public float getRatio() {
        return (float)rectWidth / (float)rectHeight;
    }

    public void setStartX(int value) {
        this.startX = value;
    }
    public void setStartY(int value) {
        this.startY = value;
    }
    public void setWidth(int value) {
        this.rectWidth = value;
    }
    public void setHeight(int value) {
        this.rectHeight = value;
    }
    public void setLabel(String value) {
        this.label = value;
    }

    public int getStartX() {
        return startX;
    }
    public int getStartY() {
        return startY;
    }
    public int getWidth() {
        return rectWidth;
    }
    public int getHeight() {
        return rectHeight;
    }
    public String getLabel() {
        return label;
    }

    public String toString() {
        return "Start: " + startX + "; " + startY + "\nSize: " + rectWidth + "; " + rectHeight + "\nLabel: " + label + "\n";
    }
}

// 边类，用于表示矩形之间的相邻关系
class Edge {
    String node1;
    String node2;
    int length;  // 共享边的长度
    
    public Edge(String node1, String node2, int length) {
        this.node1 = node1;
        this.node2 = node2;
        this.length = length;
    }
}

// 共享边信息类，存储左侧图中两个矩形之间共享边的详细信息
class SharedEdge {
    String rect1;  // 第一个矩形标签
    String rect2;  // 第二个矩形标签
    float x1, y1;  // 边的起点坐标
    float x2, y2;  // 边的终点坐标
    int length;    // 边的长度
    boolean isVertical;  // 边是否为垂直方向
    
    public SharedEdge(String rect1, String rect2, float x1, float y1, 
                      float x2, float y2, int length, boolean isVertical) {
        this.rect1 = rect1;
        this.rect2 = rect2;
        this.x1 = x1;
        this.y1 = y1;
        this.x2 = x2;
        this.y2 = y2;
        this.length = length;
        this.isVertical = isVertical;
    }
}