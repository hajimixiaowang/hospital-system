package com.hospital.registration.fee;

import com.hospital.schedule.Schedule;
import com.hospital.user.User;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * 【单元测试】计费策略：对三个策略类逐条验证计费规则与精度处理。
 * 全部为纯 POJO 测试，不启动 Spring 容器、不连接数据库。
 */
@DisplayName("计费策略单元测试")
class FeeStrategyTest {

    private static FeeContext ctx(String base, String title, String slot, String type) {
        FeeContext c = new FeeContext();
        c.setBaseFee(new BigDecimal(base));
        c.setTitleFee(new BigDecimal(title));
        c.setTimeSlot(slot);
        c.setPatientType(type);
        return c;
    }

    @ParameterizedTest(name = "[{index}] {0}：({1}+{2})→{4}")
    @CsvSource({
            // 普通患者全额：妇科 12 + 主任附加 30
            "普通全额,      12.00, 30.00, NORMAL,    42.00",
            // 医保 8 折：骨科 16 + 副主任 20
            "医保八折,      16.00, 20.00, INSURANCE, 28.80",
            // 学生 5 折：眼科 12 + 主治 10
            "学生五折,      12.00, 10.00, STUDENT,   11.00",
            // 夜间上浮 20%：与患者类型无关
            "夜间上浮,      12.00, 30.00, NIGHT,     50.40",
            // 四舍五入：42.33×0.8=33.864，保留两位应为 33.86
            "医保折后进位,  12.33, 30.00, INSURANCE, 33.86",
            // 边界：基础费与附加费均为 0
            "零费用边界,     0.00,  0.00, NORMAL,     0.00"
    })
    @DisplayName("按患者类型与时段计算挂号费")
    void calculate(String name, String base, String title, String dim, String expect) {
        FeeStrategy strategy;
        if (Schedule.SLOT_NIGHT.equals(dim)) {
            strategy = new NightFeeStrategy();
        } else if (User.PATIENT_INSURANCE.equals(dim)) {
            strategy = new InsuranceFeeStrategy();
        } else if (User.PATIENT_STUDENT.equals(dim)) {
            strategy = new StudentFeeStrategy();
        } else {
            strategy = new NormalFeeStrategy();
        }
        String slot = Schedule.SLOT_NIGHT.equals(dim) ? Schedule.SLOT_NIGHT : Schedule.SLOT_AFTERNOON;
        BigDecimal actual = strategy.calculate(ctx(base, title, slot, dim));
        assertEquals(0, new BigDecimal(expect).compareTo(actual),
                name + " 预期 " + expect + "，实际 " + actual);
    }

    @Test
    @DisplayName("策略说明文案与页面展示一致")
    void describe() {
        assertEquals("普通患者全额计费", new NormalFeeStrategy().describe());
        assertEquals("医保患者 8 折计费", new InsuranceFeeStrategy().describe());
        assertEquals("学生患者 5 折计费", new StudentFeeStrategy().describe());
        assertEquals("夜间时段上浮 20%", new NightFeeStrategy().describe());
    }

    @Test
    @DisplayName("计费基数 = 科室基础费 + 职称附加费")
    void baseAmount() {
        FeeContext c = ctx("12.00", "30.00", Schedule.SLOT_AFTERNOON, User.PATIENT_NORMAL);
        assertEquals(0, new BigDecimal("42.00").compareTo(c.getBaseAmount()));
    }
}
