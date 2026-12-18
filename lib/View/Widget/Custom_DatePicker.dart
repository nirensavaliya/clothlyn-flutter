import 'package:flutter/material.dart';

import '../Constant/App_Colors.dart';
import '../Constant/App_Font.dart';

class CustomDatePicker extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  const CustomDatePicker({super.key, required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style:  TextStyle(color: AppColors.titleColor, fontSize: 13, fontFamily: FontFamily.hanKenSemiBold),
            children: const [
              TextSpan(text: " *", style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: true,
          cursorColor: AppColors.floatingBtnColor,
          style: TextStyle(
            color: Colors.black,
            fontSize: 14,
            fontFamily: FontFamily.hanKenBold,
          ),
          textInputAction: TextInputAction.next,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return "Date is Required";
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: "dd / mm / yyyy",
            hintStyle: TextStyle(color: AppColors.titleColor, fontSize: 13, fontFamily: FontFamily.hanKenSemiBold),
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            border:  OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppColors.borderColor),
            ),
            enabledBorder:  OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppColors.borderColor),
            ),
            focusedBorder:  OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppColors.floatingBtnColor, width: 1.5),
            ),
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
          onTap: () async {
            DateTime? pickedDate = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );

            if (pickedDate != null) {
              controller.text =
              "${pickedDate.day.toString().padLeft(2, '0')}/"
                  "${pickedDate.month.toString().padLeft(2, '0')}/"
                  "${pickedDate.year}";
            }
          },
        ),
      ],
    );
  }
}
