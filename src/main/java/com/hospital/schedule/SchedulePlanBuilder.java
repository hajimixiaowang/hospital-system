package com.hospital.schedule;

import java.time.LocalDate;

/**
 * 【设计模式·建造者】抽象建造者（Builder）
 *
 * 约定每个零件设置方法返回 Builder 自身以支持链式调用，
 * 方法名与产品字段名保持一致（doctorId / startDate / endDate /
 * addTimeSlot / countPerSlot / skipWeekend），由 build() 统一产出产品。
 * 具体建造者见 {@link SchedulePlan.Builder}。
 */
public interface SchedulePlanBuilder {

    SchedulePlanBuilder doctorId(Long doctorId);

    SchedulePlanBuilder startDate(LocalDate startDate);

    SchedulePlanBuilder endDate(LocalDate endDate);

    SchedulePlanBuilder addTimeSlot(String timeSlot);

    SchedulePlanBuilder countPerSlot(int countPerSlot);

    SchedulePlanBuilder skipWeekend(boolean skipWeekend);

    SchedulePlan build();
}
