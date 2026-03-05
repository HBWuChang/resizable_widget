import 'package:flutter/material.dart';

class ResizableWidgetChildData {
  Widget widget;
  double? size;
  double? percentage;
  double? defaultPercentage;
  double? hidingPercentage;
  double? minWidth;
  double? maxWidth;
  ResizableWidgetChildData(this.widget, this.percentage,
      {this.minWidth, this.maxWidth});
}
