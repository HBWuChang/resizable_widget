[原项目](https://github.com/ibako/resizable_widget)
# resizable_widget
修改一些，加入最大最小宽度限制功能
`keepWidthWhenExtended`:“整体可用空间变大”时,优先保持这些下标对应 child 的宽度不变。
`ResizableWidget` enables users to resize the internal widgets by dragging.

This package contains simple APIs, but if needed, you can customize `ResizableWidget` flexibly.

## Example

![example](https://user-images.githubusercontent.com/76907198/119232375-0defb580-bb60-11eb-9a95-e9c84fce43f4.gif)

Shows a simple code example below.

```dart
import 'package:flutter/material.dart';
import 'package:resizable_widget/resizable_widget.dart';

class MyPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ResizableWidget(
        children: [ // required
          Container(color: Colors.greenAccent),
          Container(color: Colors.yellowAccent),
          Container(color: Colors.redAccent),
        ],
        isHorizontalSeparator: false,   // optional
        isDisabledSmartHide: false,     // optional
        separatorColor: Colors.white12, // optional
        separatorSize: 4,               // optional
        percentages: [0.2, 0.5, 0.3],   // optional
        keepWidthWhenExtended: {1},     // optional
        onResized: (infoList) =>        // optional
            print(infoList.map((x) => '(${x.size}, ${x.percentage}%)').join(", ")),
      ),
    );
  }
}
```

## Package page (pub.dev)

https://pub.dev/packages/resizable_widget

## API Document

https://pub.dev/documentation/resizable_widget/latest/resizable_widget/resizable_widget-library.html
