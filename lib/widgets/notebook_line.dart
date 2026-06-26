import 'package:flutter/material.dart';

import '../theme/app_theme.dart';



/// 語音片段或即時辨識段落（無行號，NotebookLM 風格）

class NotebookLine extends StatelessWidget {

  final String content;

  final bool isLive;

  final String? status;

  final bool isFirst;



  const NotebookLine({

    super.key,

    required this.content,

    required this.isLive,

    this.status,

    this.isFirst = false,

  });



  bool get _showStatus {

    if (isLive || status == null) return false;

    return status == 'uploading' || status == 'error';

  }



  String? _getStatusLabel() {

    switch (status) {

      case 'uploading':

        return '○ 同步中';

      case 'error':

        return '❌ 同步失敗';

      default:

        return null;

    }

  }



  @override

  Widget build(BuildContext context) {

    return Padding(

      padding: EdgeInsets.fromLTRB(24, isFirst ? 20 : 10, 24, 10),

      child: Column(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          SelectableText(

            content,

            style: TextStyle(

              fontSize: 16,

              height: 1.65,

              color: isLive ? AppColors.recording : AppColors.textPrimary,

              fontStyle: isLive ? FontStyle.italic : FontStyle.normal,

            ),

          ),

          if (_showStatus)

            Padding(

              padding: const EdgeInsets.only(top: 6),

              child: Text(

                _getStatusLabel() ?? '',

                style: TextStyle(

                  fontSize: 11,

                  color: status == 'error'

                      ? AppColors.recording

                      : AppColors.textMuted,

                ),

              ),

            ),

        ],

      ),

    );

  }

}

