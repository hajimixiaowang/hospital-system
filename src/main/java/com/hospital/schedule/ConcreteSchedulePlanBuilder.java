package com.hospital.schedule;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * 【设计模式·建造者】具体建造者（ConcreteBuilder）
 *
 * 实现 {@link SchedulePlanBuilder} 定义的每个构建步骤，维护构建过程中的
 * 中间状态，并在 {@link #build()} 中统一校验后产出 {@link SchedulePlan}。
 * 与产品类分文件存放，符合 GoF 建造者模式的标准角色划分。
 */
public class ConcreteSchedulePlanBuilder implements SchedulePlanBuilder {

    private Long doctorId;
    private LocalDate startDate;
    private LocalDate endDate;
    private final List<String> timeSlots = new ArrayList<>();
    private int countPerSlot = 20;          // 默认每时段 20 个号
    private boolean skipWeekend = false;

    @Override
    public ConcreteSchedulePlanBuilder doctorId(Long doctorId) {
        this.doctorId = doctorId;
        return this;
    }

    /** 兼容旧调用名：等价于 {@link #doctorId(Long)} */
    @Deprecated
    public ConcreteSchedulePlanBuilder doctor(Long doctorId) {
        return doctorId(doctorId);
    }

    @Override
    public ConcreteSchedulePlanBuilder startDate(LocalDate startDate) {
        this.startDate = startDate;
        return this;
    }

    @Override
    public ConcreteSchedulePlanBuilder endDate(LocalDate endDate) {
        this.endDate = endDate;
        return this;
    }

    /** 兼容旧调用名：同时设置起止日期 */
    @Deprecated
    public ConcreteSchedulePlanBuilder dateRange(LocalDate startDate, LocalDate endDate) {
        return startDate(startDate).endDate(endDate);
    }

    @Override
    public ConcreteSchedulePlanBuilder addTimeSlot(String timeSlot) {
        if (timeSlot != null && !timeSlot.trim().isEmpty() && !this.timeSlots.contains(timeSlot)) {
            this.timeSlots.add(timeSlot);   // 去重：同一时段重复提交不会放出双份号源
        }
        return this;
    }

    @Override
    public ConcreteSchedulePlanBuilder countPerSlot(int countPerSlot) {
        this.countPerSlot = countPerSlot;
        return this;
    }

    @Override
    public ConcreteSchedulePlanBuilder skipWeekend(boolean skipWeekend) {
        this.skipWeekend = skipWeekend;
        return this;
    }

    /** 构建时统一校验，非法配置直接失败，绝不带病投产 */
    @Override
    public SchedulePlan build() {
        if (doctorId == null) {
            throw new IllegalArgumentException("排班计划必须指定医生");
        }
        if (startDate == null || endDate == null || endDate.isBefore(startDate)) {
            throw new IllegalArgumentException("排班日期范围不合法");
        }
        if (timeSlots.isEmpty()) {
            throw new IllegalArgumentException("至少指定一个放号时段");
        }
        for (String slot : timeSlots) {
            if (!Schedule.SLOT_MORNING.equals(slot)
                    && !Schedule.SLOT_AFTERNOON.equals(slot)
                    && !Schedule.SLOT_NIGHT.equals(slot)) {
                throw new IllegalArgumentException("非法的放号时段：" + slot);
            }
        }
        if (countPerSlot <= 0 || countPerSlot > 200) {
            throw new IllegalArgumentException("每时段号数必须在 1~200 之间");
        }
        if (startDate.isBefore(LocalDate.now())) {
            throw new IllegalArgumentException("排班起始日期不能早于今天");
        }
        return new SchedulePlan(this);
    }

    // ---- 包级可见的只读访问器：仅供同包产品类构造时读取 ----

    Long getDoctorId() {
        return doctorId;
    }

    LocalDate getStartDate() {
        return startDate;
    }

    LocalDate getEndDate() {
        return endDate;
    }

    List<String> getTimeSlots() {
        return timeSlots;
    }

    int getCountPerSlot() {
        return countPerSlot;
    }

    boolean isSkipWeekend() {
        return skipWeekend;
    }
}
