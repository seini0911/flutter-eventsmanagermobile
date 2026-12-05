import 'package:josent/core/common/bottomNavigationBar/bloc/navigation_bloc.dart';
import 'package:josent/core/common/bottomNavigationBar/bloc/navigation_event.dart';
import 'package:josent/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BottomNavBar extends StatelessWidget {
  
  final List<BottomNavigationBarItem> items;
  final int currentIndex;
  const BottomNavBar({super.key, required this.items, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      iconSize: 28,
      selectedItemColor: AppColors.primaryColor,
      unselectedItemColor: AppColors.primaryLightColor,
      items: items,
      currentIndex:  currentIndex,
      onTap: (index){
        context.read<NavigationBloc>().add(NavigateTo(index: index));
      },
    );
  }
}