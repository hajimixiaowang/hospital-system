package com.hospital.schedule;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * 【设计模式·建造者】排班计划（Product） —— 负责人：冯冠丰
 *
 * 角色划分（GoF 标准结构）：
 *   Product（产品）                  —— SchedulePlan
 *   Builder（抽象建造者接口）        —— SchedulePlanBuilder
 *   ConcreteBuilder（具体建造者）    —— ConcreteSchedulePlanBuilder
 *   Director（指导者）               —— SchedulePlanDirector
 *
 * 为什么需要建造者：
 *   排班计划参数多且大部分可选（医生、日期范围、每周哪几天、时段集合、
 *   每时段号数、是否跳过周末）。用重叠构造器会产生大量重载，调用方容易
 *   把相邻的两个 int 参数传反，且强迫传 null。建造者链式设置可读性强，
 *   build() 时统一校验，构建与表示分离。
 *
 * 收益（写进报告）：
 *   1. 可选参数不再强迫传 null，未设置的项走默认值
 *   2. 参数含义一目了然，杜绝"连续同类型参数传反"的隐患
 *   3. 校验集中在 build()，非法计划根本无法被构造出来
 */
public class SchedulePlan {

    private final Long doctorId;
    private final LocalDate startDate;
    private final LocalDate endDate;
    private final List<String> timeSlots;      // 哪些时段放号
    private final int countPerSlot;            // 每时段号数
    private final boolean skipWeekend;         // 是否跳过周末

    /**
     * 构造器包级可见：由同包的具体建造者创建，校验必然在 build() 中执行，
     * 外部无法绕过建造者直接 new 出产品。
     */
    SchedulePlan(ConcreteSchedulePlanBuilder builder) {
        this.doctorId = builder.getDoctorId();
        this.startDate = builder.getStartDate();
        this.endDate = builder.getEndDate();
        this.timeSlots = builder.getTimeSlots();
        this.countPerSlot = builder.getCountPerSlot();
        this.skipWeekend = builder.isSkipWeekend();
    }

    /** 建造者入口：返回抽象建造者，便于替换具体建造者 */
    public static SchedulePlanBuilder builder() {
        return new ConcreteSchedulePlanBuilder();
    }

    /** 展开计划：生成 放号日期 x 时段 的笛卡尔积明细（周末按需过滤） */
    public List<Schedule> expand() {
        List<Schedule> result = new ArrayList<>();
        LocalDate d = startDate;
        while (!d.isAfter(endDate)) {
            if (!(skipWeekend
                    && (d.getDayOfWeek() == DayOfWeek.SATURDAY
                    || d.getDayOfWeek() == DayOfWeek.SUNDAY))) {
                for (String slot : timeSlots) {
                    Schedule s = new Schedule();
                    s.setDoctorId(doctorId);
                    s.setWorkDate(d);
                    s.setTimeSlot(slot);
                    s.setTotalCount(countPerSlot);
                    s.setRemainCount(countPerSlot);
                    s.setStatus(Schedule.STATUS_OPEN);
                    result.add(s);
                }
            }
            d = d.plusDays(1);
        }
        return result;
    }

    public Long getDoctorId() {
        return doctorId;
    }

    public LocalDate getStartDate() {
        return startDate;
    }

    public LocalDate getEndDate() {
        return endDate;
    }

    public List<String> getTimeSlots() {
        return timeSlots;
    }

    public int getCountPerSlot() {
        return countPerSlot;
    }

    public boolean isSkipWeekend() {
        return skipWeekend;
    }

    /**
     * 旧版嵌套建造者的兼容壳，等价于 {@link ConcreteSchedulePlanBuilder}。
     * 新代码请使用 {@link SchedulePlan#builder()} 或直接使用顶层具体建造者。
     */
    @Deprecated
    public static class Builder extends ConcreteSchedulePlanBuilder {

        @Override
        public Builder doctor(Long doctorId) {
            super.doctor(doctorId);
            return this;
        }

        @Override
        public Builder dateRange(LocalDate startDate, LocalDate endDate) {
            super.dateRange(startDate, endDate);
            return this;
        }
    }
}
