package com.hospital.registration.fee;

import com.hospital.schedule.Schedule;
import com.hospital.user.User;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 【单元测试】策略选择器：验证"夜间优先、按患者类型分派、未知类型回落"三条选择规则。
 * 构造器直接注入策略列表，等价于 Spring 收集 Bean 的行为，无需启动容器。
 */
@DisplayName("计费策略选择单元测试")
class FeeCalculatorTest {

    private FeeCalculator calculator;

    @BeforeEach
    void setUp() {
        calculator = new FeeCalculator(Arrays.asList(
                new NormalFeeStrategy(), new InsuranceFeeStrategy(),
                new StudentFeeStrategy(), new NightFeeStrategy()));
    }

    private static FeeContext ctx(String base, String title, String slot, String type) {
        FeeContext c = new FeeContext();
        c.setBaseFee(new BigDecimal(base));
        c.setTitleFee(new BigDecimal(title));
        c.setTimeSlot(slot);
        c.setPatientType(type);
        return c;
    }

    @Test
    @DisplayName("夜间时段优先于患者类型：学生夜间按上浮 20% 计费")
    void nightTakesPriority() {
        FeeContext c = ctx("12.00", "10.00", Schedule.SLOT_NIGHT, User.PATIENT_STUDENT);
        // 22.00 × 1.2 = 26.40，而不是 22.00 × 0.5 = 11.00
        assertEquals(0, new BigDecimal("26.40").compareTo(calculator.calcFee(c)));
        assertTrue(calculator.select(c) instanceof NightFeeStrategy);
    }

    @Test
    @DisplayName("按患者类型分派到对应策略")
    void dispatchByPatientType() {
        assertEquals(0, new BigDecimal("42.00").compareTo(
                calculator.calcFee(ctx("12.00", "30.00", Schedule.SLOT_MORNING, User.PATIENT_NORMAL))));
        assertEquals(0, new BigDecimal("28.80").compareTo(
                calculator.calcFee(ctx("16.00", "20.00", Schedule.SLOT_AFTERNOON, User.PATIENT_INSURANCE))));
        assertEquals(0, new BigDecimal("11.00").compareTo(
                calculator.calcFee(ctx("12.00", "10.00", Schedule.SLOT_AFTERNOON, User.PATIENT_STUDENT))));
    }

    @Test
    @DisplayName("患者类型为空或未知时回落到普通策略，不抛异常")
    void fallbackToNormal() {
        FeeContext c = ctx("12.00", "30.00", Schedule.SLOT_AFTERNOON, null);
        assertEquals(0, new BigDecimal("42.00").compareTo(calculator.calcFee(c)));
        assertTrue(calculator.select(c) instanceof NormalFeeStrategy);

        FeeContext unknown = ctx("12.00", "30.00", Schedule.SLOT_AFTERNOON, "VIP");
        assertEquals(0, new BigDecimal("42.00").compareTo(calculator.calcFee(unknown)));
    }

    @Test
    @DisplayName("页面预览返回当前生效策略的说明")
    void previewDescription() {
        assertEquals("夜间时段上浮 20%", calculator.previewDescription(
                ctx("12.00", "30.00", Schedule.SLOT_NIGHT, User.PATIENT_INSURANCE)));
        assertEquals("医保患者 8 折计费", calculator.previewDescription(
                ctx("12.00", "30.00", Schedule.SLOT_AFTERNOON, User.PATIENT_INSURANCE)));
    }
}
