import 'package:flutter/material.dart';
import 'resizable_widget_args_info.dart';
import 'resizable_widget_child_data.dart';
import 'separator.dart';
import 'separator_args_info.dart';
import 'widget_size_info.dart';

typedef SeparatorFactory = Widget Function(SeparatorArgsBasicInfo basicInfo);

class ResizableWidgetModel {
  ResizableWidgetArgsInfo _info;
  final children = <ResizableWidgetChildData>[];
  double? maxSize;
  double? get maxSizeWithoutSeparators => maxSize == null
      ? null
      : maxSize! - (children.length ~/ 2) * _info.separatorSize;

  ResizableWidgetModel(this._info);

  void updateArgs(ResizableWidgetArgsInfo info) {
    _info = info;

    var childIndex = 0;
    for (var c in children) {
      if (c.widget is Separator) {
        continue;
      }

      c.widget = info.children[childIndex];
      c.minWidth = info.minWidths?[childIndex];
      c.maxWidth = info.maxWidths?[childIndex];
      childIndex++;
    }
  }

  void init(SeparatorFactory separatorFactory) {
    final originalChildren = _info.children;
    final size = originalChildren.length;
    final originalPercentages =
        _info.percentages ?? List.filled(size, 1 / size);
    for (var i = 0; i < size - 1; i++) {
      children.add(ResizableWidgetChildData(
          originalChildren[i], originalPercentages[i],
          minWidth: _info.minWidths?[i], maxWidth: _info.maxWidths?[i]));
      children.add(ResizableWidgetChildData(
          separatorFactory.call(SeparatorArgsBasicInfo(
            2 * i + 1,
            _info.isHorizontalSeparator,
            _info.isDisabledSmartHide,
            _info.separatorSize,
            _info.separatorColor,
          )),
          null));
    }
    children.add(ResizableWidgetChildData(
        originalChildren[size - 1], originalPercentages[size - 1],
        minWidth: _info.minWidths?[size - 1],
        maxWidth: _info.maxWidths?[size - 1]));
  }

  void setSizeIfNeeded(BoxConstraints constraints) {
    final max = _info.isHorizontalSeparator
        ? constraints.maxHeight
        : constraints.maxWidth;
    var isMaxSizeChanged = maxSize == null || maxSize! != max;
    if (!isMaxSizeChanged || children.isEmpty) {
      return;
    }

    final previousRemain = maxSizeWithoutSeparators;
    final previousChildSizes = <int, double>{};
    var previousChildIndex = 0;
    for (var c in children) {
      if (c.widget is Separator) {
        continue;
      }
      if (c.size != null) {
        previousChildSizes[previousChildIndex] = c.size!;
      }
      previousChildIndex++;
    }

    maxSize = max;
    final remain = maxSizeWithoutSeparators!;

    final shouldKeepWidthWhenExtended = previousRemain != null &&
        remain > previousRemain &&
        (_info.keepWidthWhenExtended?.isNotEmpty ?? false);

    if (shouldKeepWidthWhenExtended) {
      final applied = _setSizeKeepWidthWhenExtended(remain, previousChildSizes);
      if (!applied) {
        _setSizeWithPercentages(remain);
      }
    } else {
      _setSizeWithPercentages(remain);
    }

    _updatePercentages(remain);
  }

  void _setSizeWithPercentages(double remain) {
    // First pass: calculate sizes based on percentages and apply constraints
    double totalAllocatedSize = 0;
    List<ResizableWidgetChildData> constrainedChildren = [];
    List<ResizableWidgetChildData> flexibleChildren = [];

    for (var c in children) {
      if (c.widget is Separator) {
        c.percentage = 0;
        c.size = _info.separatorSize;
      } else {
        var calculatedSize = remain * c.percentage!;

        // Check if this widget will be constrained
        bool isConstrained = false;
        if (c.minWidth != null && calculatedSize < c.minWidth!) {
          calculatedSize = c.minWidth!;
          isConstrained = true;
        }
        if (c.maxWidth != null &&
            c.maxWidth! > 0 &&
            calculatedSize > c.maxWidth!) {
          calculatedSize = c.maxWidth!;
          isConstrained = true;
        }

        c.size = calculatedSize;
        totalAllocatedSize += calculatedSize;

        if (isConstrained) {
          constrainedChildren.add(c);
        } else {
          flexibleChildren.add(c);
        }
      }
    }

    // Second pass: redistribute remaining space to flexible widgets
    double remainingSpace = remain - totalAllocatedSize;
    if (flexibleChildren.isNotEmpty && remainingSpace.abs() > 0.01) {
      double perWidgetExtra = remainingSpace / flexibleChildren.length;
      for (var c in flexibleChildren) {
        var newSize = c.size! + perWidgetExtra;

        // Apply constraints again after redistribution
        if (c.minWidth != null && newSize < c.minWidth!) {
          newSize = c.minWidth!;
        }
        if (c.maxWidth != null && c.maxWidth! > 0 && newSize > c.maxWidth!) {
          newSize = c.maxWidth!;
        }

        c.size = newSize;
      }

      // If redistribution caused some flexible widgets to become constrained,
      // redistribute again for the truly flexible ones
      double totalFlexibleSize =
          flexibleChildren.fold<double>(0, (sum, c) => sum + c.size!);
      double secondPassRemainingSpace = remain -
          totalAllocatedSize -
          (totalFlexibleSize -
              flexibleChildren.fold<double>(
                  0, (sum, c) => sum + (remain * c.percentage!)));

      if (secondPassRemainingSpace.abs() > 0.01) {
        List<ResizableWidgetChildData> trulyFlexible = [];
        for (var c in flexibleChildren) {
          bool stillFlexible = true;
          if (c.minWidth != null && c.size! == c.minWidth!) {
            stillFlexible = false;
          }
          if (c.maxWidth != null && c.maxWidth! > 0 && c.size! == c.maxWidth!) {
            stillFlexible = false;
          }
          if (stillFlexible) {
            trulyFlexible.add(c);
          }
        }

        if (trulyFlexible.isNotEmpty) {
          double perWidgetExtra2 =
              secondPassRemainingSpace / trulyFlexible.length;
          for (var c in trulyFlexible) {
            c.size = c.size! + perWidgetExtra2;
          }
        }
      }
    }

    // Keep for backward compatibility; value is not used.
    // ignore: unused_local_variable
    constrainedChildren;
  }

  bool _setSizeKeepWidthWhenExtended(
      double remain, Map<int, double> previousChildSizes) {
    final keepSet = _info.keepWidthWhenExtended;
    if (keepSet == null || keepSet.isEmpty) {
      return false;
    }

    final flexibleChildren = <ResizableWidgetChildData>[];
    final flexibleWeights = <ResizableWidgetChildData, double>{};
    var fixedSum = 0.0;
    var childIndex = 0;

    for (var c in children) {
      if (c.widget is Separator) {
        c.percentage = 0;
        c.size = _info.separatorSize;
        continue;
      }

      final previousSize = previousChildSizes[childIndex];
      final shouldKeep = keepSet.contains(childIndex) && previousSize != null;
      if (shouldKeep) {
        final keptSize = _clampSize(c, previousSize!);
        c.size = keptSize;
        fixedSum += keptSize;
      } else {
        flexibleChildren.add(c);
        final fallbackSize = remain * (c.percentage ?? 0);
        final baseWeight = previousSize ?? fallbackSize;
        flexibleWeights[c] = baseWeight > 0 ? baseWeight : 1;
      }

      childIndex++;
    }

    final remainForFlexible = remain - fixedSum;
    if (remainForFlexible < 0) {
      return false;
    }

    if (flexibleChildren.isEmpty) {
      return false;
    }

    _distributeWithConstraints(
      targets: flexibleChildren,
      weights: flexibleWeights,
      totalSize: remainForFlexible,
    );

    return true;
  }

  void _distributeWithConstraints({
    required List<ResizableWidgetChildData> targets,
    required Map<ResizableWidgetChildData, double> weights,
    required double totalSize,
  }) {
    const epsilon = 0.01;
    final pending = List<ResizableWidgetChildData>.from(targets);
    var remaining = totalSize;
    var guard = 0;

    while (pending.isNotEmpty && guard < 24) {
      guard++;
      var weightSum = 0.0;
      for (var c in pending) {
        final w = weights[c] ?? 1;
        weightSum += w > 0 ? w : 1;
      }

      final nextPending = <ResizableWidgetChildData>[];
      var hasClamped = false;

      for (var c in pending) {
        final rawWeight = weights[c] ?? 1;
        final normalizedWeight = rawWeight > 0 ? rawWeight : 1;
        final proposedSize = remaining * normalizedWeight / weightSum;
        final clampedSize = _clampSize(c, proposedSize);
        final isClamped = (clampedSize - proposedSize).abs() > epsilon;

        if (isClamped) {
          c.size = clampedSize;
          remaining -= clampedSize;
          hasClamped = true;
        } else {
          nextPending.add(c);
        }
      }

      if (!hasClamped) {
        for (var c in pending) {
          final rawWeight = weights[c] ?? 1;
          final normalizedWeight = rawWeight > 0 ? rawWeight : 1;
          c.size = _clampSize(c, remaining * normalizedWeight / weightSum);
        }
        return;
      }

      pending
        ..clear()
        ..addAll(nextPending);

      if (remaining <= epsilon) {
        for (var c in pending) {
          c.size = _clampSize(c, 0);
        }
        return;
      }
    }

    if (pending.isNotEmpty) {
      var weightSum = 0.0;
      for (var c in pending) {
        final rawWeight = weights[c] ?? 1;
        weightSum += rawWeight > 0 ? rawWeight : 1;
      }
      for (var c in pending) {
        final rawWeight = weights[c] ?? 1;
        final normalizedWeight = rawWeight > 0 ? rawWeight : 1;
        c.size = _clampSize(c, remaining * normalizedWeight / weightSum);
      }
    }
  }

  double _clampSize(ResizableWidgetChildData child, double size) {
    var result = size;
    if (child.minWidth != null && result < child.minWidth!) {
      result = child.minWidth!;
    }
    if (child.maxWidth != null &&
        child.maxWidth! > 0 &&
        result > child.maxWidth!) {
      result = child.maxWidth!;
    }
    return result;
  }

  void _updatePercentages(double remain) {
    for (var c in children) {
      if (c.widget is Separator) {
        continue;
      }
      c.percentage = c.size! / remain;
      c.defaultPercentage = c.percentage;
    }
  }

  void resize(int separatorIndex, Offset offset) {
    final leftChange = _resizeImpl(separatorIndex - 1, offset);
    final rightChange = _resizeImpl(separatorIndex + 1, offset * (-1));

    // If actual changes don't sum to zero, one side hit a constraint
    final totalChange = leftChange + rightChange;
    if (totalChange.abs() > 0.01) {
      // Revert both sides
      _resizeImpl(
          separatorIndex - 1,
          _info.isHorizontalSeparator
              ? Offset(0, -leftChange)
              : Offset(-leftChange, 0));
      _resizeImpl(
          separatorIndex + 1,
          _info.isHorizontalSeparator
              ? Offset(0, -rightChange)
              : Offset(-rightChange, 0));

      // Apply limited change that both sides can accommodate
      final limitedChange =
          (leftChange.abs() < rightChange.abs() ? leftChange : -rightChange) *
              (leftChange.sign + rightChange.sign).abs() /
              2;
      _resizeImpl(
          separatorIndex - 1,
          _info.isHorizontalSeparator
              ? Offset(0, limitedChange)
              : Offset(limitedChange, 0));
      _resizeImpl(
          separatorIndex + 1,
          _info.isHorizontalSeparator
              ? Offset(0, -limitedChange)
              : Offset(-limitedChange, 0));
    }
  }

  void callOnResized() {
    _info.onResized?.call(children
        .where((x) => x.widget is! Separator)
        .map((x) => WidgetSizeInfo(x.size!, x.percentage!))
        .toList());
  }

  bool tryHideOrShow(int separatorIndex) {
    if (_info.isDisabledSmartHide) {
      return false;
    }

    final isLeft = separatorIndex == 1;
    final isRight = separatorIndex == children.length - 2;
    if (!isLeft && !isRight) {
      // valid only for both ends.
      return false;
    }

    final target = children[isLeft ? 0 : children.length - 1];
    final size = target.size!;
    final coefficient = isLeft ? 1 : -1;
    if (_isNearlyZero(size)) {
      // show
      final offsetScala =
          maxSize! * (target.hidingPercentage ?? target.defaultPercentage!) -
              size;
      final offset = _info.isHorizontalSeparator
          ? Offset(0, offsetScala * coefficient)
          : Offset(offsetScala * coefficient, 0);
      resize(separatorIndex, offset);
    } else {
      // hide
      target.hidingPercentage = target.percentage!;
      final offsetScala = maxSize! * target.hidingPercentage!;
      final offset = _info.isHorizontalSeparator
          ? Offset(0, -offsetScala * coefficient)
          : Offset(-offsetScala * coefficient, 0);
      resize(separatorIndex, offset);
    }

    return true;
  }

  double _resizeImpl(int widgetIndex, Offset offset) {
    final size = children[widgetIndex].size ?? 0;
    var newSize = size + (_info.isHorizontalSeparator ? offset.dy : offset.dx);

    // Apply min/max constraints
    final child = children[widgetIndex];
    if (child.minWidth != null && newSize < child.minWidth!) {
      newSize = child.minWidth!;
    }
    if (child.maxWidth != null &&
        child.maxWidth! > 0 &&
        newSize > child.maxWidth!) {
      newSize = child.maxWidth!;
    }

    children[widgetIndex].size = newSize;
    children[widgetIndex].percentage =
        children[widgetIndex].size! / maxSizeWithoutSeparators!;

    // Return the actual change applied (not the new size)
    return newSize - size;
  }

  bool _isNearlyZero(double size) {
    return size < 2;
  }
}
