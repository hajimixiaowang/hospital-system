package com.hospital.schedule;

import java.time.LocalDate;
import java.util.List;

/**
 * 【设计模式·建造者】指导者（Director）
 *
 * 负责按固定步骤调用 {@link SchedulePlanBuilder} 组装产品，调用方无需了解
 * 产品的内部表示与组装细节，只依赖抽象建造者接口。
 */
public class SchedulePlanDirector {

    private final SchedulePlanBuilder builder;

    public SchedulePlanDirector(SchedulePlanBuilder builder) {
        this.builder = builder;
    }

    /**
     * 按既定步骤构建排班计划：设置医生与日期范围 -> 逐项添加时段
     * -> 可选设置每时段号数 -> 设置是否跳过周末 -> build() 产出产品。
     */
    public SchedulePlan construct(Long doctorId, LocalDate startDate, LocalDate endDate,
                                  List<String> timeSlots, Integer countPerSlot,
                                  boolean skipWeekend) {
        builder.doctorId(doctorId)
                .startDate(startDate)
                .endDate(endDate);
        for (String slot : timeSlots) {
            builder.addTimeSlot(slot);
        }
        if (countPerSlot != null) {
            builder.countPerSlot(countPerSlot);
        }
        builder.skipWeekend(skipWeekend);
        return builder.build();
    }
}
