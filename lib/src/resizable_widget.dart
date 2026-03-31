import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:resizable_widget/src/resizable_widget_args_info.dart';
import 'resizable_widget_child_data.dart';
import 'resizable_widget_controller.dart';
import 'separator.dart';
import 'widget_size_info.dart';

/// The callback argument type of [ResizableWidget.onResized].
typedef OnResizedFunc = void Function(List<WidgetSizeInfo> infoList);

/// Holds resizable widgets as children.
/// Users can resize the internal widgets by dragging.
class ResizableWidget extends StatefulWidget {
  /// Resizable widget list.
  final List<Widget> children;

  /// Sets the default [children] width or height as percentages.
  ///
  /// If you set this value,
  /// the length of [percentages] must match the one of [children],
  /// and the sum of [percentages] must be equal to 1.
  ///
  /// If this value is [null], [children] will be split into the same size.
  final List<double>? percentages;

  final List<double>? maxWidths;
  final List<double>? minWidths;

  /// Child indexes whose width should be kept when the available size extends.
  ///
  /// The index is based on [children] (separator widgets are not counted).
  /// This behavior is only applied when the total available size becomes larger.
  final Set<int>? keepWidthWhenExtended;

  /// When set to true, creates horizontal separators.
  @Deprecated('Use [isHorizontalSeparator] instead')
  final bool isColumnChildren;

  /// When set to true, creates horizontal separators.
  final bool isHorizontalSeparator;

  /// When set to true, Smart-Hide-Function is disabled.
  ///
  /// Smart-Hide-Function is that users can hide / show the both ends widgets
  /// by double-clicking the separators.
  final bool isDisabledSmartHide;

  /// Separator size.
  final double separatorSize;

  /// Separator color.
  final Color separatorColor;

  /// Callback of the resizing event.
  /// You can get the size and percentage of the internal widgets.
  ///
  /// Note that [onResized] is called every frame when resizing [children].
  final OnResizedFunc? onResized;

  /// Creates [ResizableWidget].
  ResizableWidget({
    Key? key,
    required this.children,
    this.percentages,
    this.maxWidths,
    this.minWidths,
    this.keepWidthWhenExtended,
    @Deprecated('Use [isHorizontalSeparator] instead')
    this.isColumnChildren = false,
    this.isHorizontalSeparator = false,
    this.isDisabledSmartHide = false,
    this.separatorSize = 4,
    this.separatorColor = Colors.white12,
    this.onResized,
  }) : super(key: key) {
    assert(children.isNotEmpty);
    assert(percentages == null || percentages!.length == children.length);
    assert(_isValidPercentages(percentages));
    assert(maxWidths == null || maxWidths!.length == children.length);
    assert(minWidths == null || minWidths!.length == children.length);
    assert(keepWidthWhenExtended == null ||
        keepWidthWhenExtended!
            .every((index) => index >= 0 && index < children.length));
  }

  static bool _isValidPercentages(List<double>? percentages) {
    if (percentages == null) {
      return true;
    }
    if (percentages.isEmpty) {
      return false;
    }

    final sum = percentages.reduce((value, element) => value + element);
    if (!sum.isFinite) {
      return false;
    }

    const epsilon = 1e-6;
    return (sum - 1).abs() <= epsilon;
  }

  @override
  _ResizableWidgetState createState() => _ResizableWidgetState();
}

class _ResizableWidgetState extends State<ResizableWidget> {
  late ResizableWidgetArgsInfo _info;
  late ResizableWidgetController _controller;

  @override
  void initState() {
    super.initState();

    _info = ResizableWidgetArgsInfo(widget);
    _controller = ResizableWidgetController(_info);
  }

  @override
  void didUpdateWidget(covariant ResizableWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    _info = ResizableWidgetArgsInfo(widget);

    if (_shouldRecreateController(oldWidget, widget)) {
      _controller.dispose();
      _controller = ResizableWidgetController(_info);
      return;
    }

    _controller.updateArgs(_info);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _shouldRecreateController(
      ResizableWidget oldWidget, ResizableWidget newWidget) {
    return oldWidget.children.length != newWidget.children.length ||
        !listEquals(oldWidget.percentages, newWidget.percentages) ||
        !listEquals(oldWidget.maxWidths, newWidget.maxWidths) ||
        !listEquals(oldWidget.minWidths, newWidget.minWidths) ||
        oldWidget.isColumnChildren != newWidget.isColumnChildren ||
        oldWidget.isHorizontalSeparator != newWidget.isHorizontalSeparator ||
        oldWidget.isDisabledSmartHide != newWidget.isDisabledSmartHide ||
        oldWidget.separatorSize != newWidget.separatorSize ||
        oldWidget.separatorColor != newWidget.separatorColor;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          _controller.setSizeIfNeeded(constraints);
          return StreamBuilder(
            stream: _controller.eventStream.stream,
            builder: (context, snapshot) => _info.isHorizontalSeparator
                ? Column(
                    children: _controller.children.map(_buildChild).toList())
                : Row(children: _controller.children.map(_buildChild).toList()),
          );
        },
      );

  Widget _buildChild(ResizableWidgetChildData child) {
    if (child.widget is Separator) {
      return child.widget;
    }

    return SizedBox(
      width: _info.isHorizontalSeparator ? double.infinity : child.size,
      height: _info.isHorizontalSeparator ? child.size : double.infinity,
      child: child.widget,
    );
  }
}
