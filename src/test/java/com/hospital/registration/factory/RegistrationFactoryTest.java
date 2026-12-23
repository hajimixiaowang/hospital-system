package com.hospital.registration.factory;

import com.hospital.common.BizException;
import com.hospital.registration.Registration;
import com.hospital.registration.fee.FeeCalculator;
import com.hospital.registration.fee.InsuranceFeeStrategy;
import com.hospital.registration.fee.NightFeeStrategy;
import com.hospital.registration.fee.NormalFeeStrategy;
import com.hospital.registration.fee.StudentFeeStrategy;
import com.hospital.schedule.Schedule;
import com.hospital.schedule.ScheduleMapper;
import com.hospital.schedule.ScheduleView;
import com.hospital.user.User;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.math.BigDecimal;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 【单元测试】工厂方法 + 模板流程：验证"占号 → 算费 → 组装"三步骨架。
 * ScheduleMapper 用 JDK 动态代理桩替代（只关心 deductRemain 的返回值），
 * 因此不依赖 MySQL，也不会真的改库。
 */
@DisplayName("挂号工厂单元测试")
class RegistrationFactoryTest {

    private FeeCalculator feeCalculator;
    private NormalRegistrationFactory normalFactory;
    private ExpertRegistrationFactory expertFactory;
    private EmergencyRegistrationFactory emergencyFactory;

    /** 桩：deductRemain 返回指定影响行数，其余方法返回默认值 */
    private static ScheduleMapper stubMapper(final int updatedRows) {
        return (ScheduleMapper) Proxy.newProxyInstance(
                ScheduleMapper.class.getClassLoader(),
                new Class<?>[]{ScheduleMapper.class},
                new InvocationHandler() {
                    @Override
                    public Object invoke(Object proxy, Method method, Object[] args) {
                        if ("deductRemain".equals(method.getName())) {
                            return updatedRows;
                        }
                        Class<?> rt = method.getReturnType();
                        if (rt == int.class) {
                            return 0;
                        }
                        if (rt == boolean.class) {
                            return false;
                        }
                        return null;
                    }
                });
    }

    private static ScheduleView view(long id, String base, String title, String slot) {
        ScheduleView v = new ScheduleView();
        v.setId(id);
        v.setBaseFee(new BigDecimal(base));
        v.setTitleFee(new BigDecimal(title));
        v.setTimeSlot(slot);
        v.setRemainCount(1);
        return v;
    }

    @BeforeEach
    void setUp() {
        feeCalculator = new FeeCalculator(Arrays.asList(
                new NormalFeeStrategy(), new InsuranceFeeStrategy(),
                new StudentFeeStrategy(), new NightFeeStrategy()));
        normalFactory = new NormalRegistrationFactory(stubMapper(1), new NormalRegistration());
        expertFactory = new ExpertRegistrationFactory(stubMapper(1), new ExpertRegistration());
        emergencyFactory = new EmergencyRegistrationFactory(stubMapper(1), new EmergencyRegistration());
    }

    @Test
    @DisplayName("三类具体工厂的产品族标识、单号前缀与费用下限")
    void productFamily() {
        assertEquals(Registration.TYPE_NORMAL, normalFactory.regType());
        assertEquals("NM", new NormalRegistration().regNoPrefix());
        assertEquals(0, BigDecimal.ZERO.compareTo(normalFactory.minFee()));

        assertEquals(Registration.TYPE_EXPERT, expertFactory.regType());
        assertEquals("EX", new ExpertRegistration().regNoPrefix());
        assertEquals(0, new BigDecimal("20.00").compareTo(expertFactory.minFee()));

        assertEquals(Registration.TYPE_EMERGENCY, emergencyFactory.regType());
        assertEquals("ER", new EmergencyRegistration().regNoPrefix());
        assertEquals(0, new BigDecimal("10.00").compareTo(emergencyFactory.minFee()));

        // 有效时限：普通 24h、专家 48h、急诊 2h
        assertEquals(24, new NormalRegistration().validHours());
        assertEquals(48, new ExpertRegistration().validHours());
        assertEquals(2, new EmergencyRegistration().validHours());

        assertEquals("普通门诊", normalFactory.describe());
        assertEquals("专家门诊", expertFactory.describe());
        assertEquals("急诊（优先处置）", emergencyFactory.describe());
    }

    @Test
    @DisplayName("专家号正常下单：医保患者 36.00 × 0.8 = 28.80，单号以 EX 开头")
    void createExpertRegistration() {
        Registration reg = expertFactory.create(7L, view(15L, "16.00", "20.00", Schedule.SLOT_AFTERNOON),
                feeCalculator, User.PATIENT_INSURANCE);
        assertEquals(Registration.TYPE_EXPERT, reg.getRegType());
        assertEquals(0, new BigDecimal("28.80").compareTo(reg.getFee()));
        assertEquals(Registration.STATUS_BOOKED, reg.getStatus());
        assertEquals(Long.valueOf(7L), reg.getPatientId());
        assertEquals(Long.valueOf(15L), reg.getScheduleId());
        assertNotNull(reg.getRegNo());
        assertTrue(reg.getRegNo().startsWith("EX"), "单号应带专家前缀，实际为 " + reg.getRegNo());
        // 前缀 2 位 + yyyyMMddHHmmssSSS 17 位
        assertEquals(19, reg.getRegNo().length());
    }

    @Test
    @DisplayName("占号失败（影响行数为 0）抛出业务异常，不产生挂号单")
    void deductFailed() {
        ExpertRegistrationFactory factory =
                new ExpertRegistrationFactory(stubMapper(0), new ExpertRegistration());
        BizException e = assertThrows(BizException.class, () ->
                factory.create(7L, view(15L, "16.00", "20.00", Schedule.SLOT_AFTERNOON),
                        feeCalculator, User.PATIENT_NORMAL));
        assertEquals("手慢了，该号源已被约满", e.getMessage());
    }

    @Test
    @DisplayName("费用下限兜底：学生 5 折后 11.00 低于专家下限 20.00，实收 20.00")
    void minFeeFloorForExpert() {
        Registration reg = expertFactory.create(9L, view(19L, "12.00", "10.00", Schedule.SLOT_AFTERNOON),
                feeCalculator, User.PATIENT_STUDENT);
        // (12+10)×0.5 = 11.00 < 20.00，按产品下限兜底
        assertEquals(0, new BigDecimal("20.00").compareTo(reg.getFee()));
    }

    @Test
    @DisplayName("未触及下限时不改写策略结果：急诊学生 11.00 高于下限 10.00，实收 11.00")
    void noFloorWhenAboveMin() {
        Registration reg = emergencyFactory.create(9L, view(19L, "12.00", "10.00", Schedule.SLOT_AFTERNOON),
                feeCalculator, User.PATIENT_STUDENT);
        assertEquals(0, new BigDecimal("11.00").compareTo(reg.getFee()));
    }

    @Test
    @DisplayName("夜间时段在工厂流程中同样优先：普通号夜间 (12+30)×1.2 = 50.40")
    void nightFeeInFactory() {
        Registration reg = normalFactory.create(1L, view(11L, "12.00", "30.00", Schedule.SLOT_NIGHT),
                feeCalculator, User.PATIENT_NORMAL);
        assertEquals(0, new BigDecimal("50.40").compareTo(reg.getFee()));
        assertEquals(Registration.TYPE_NORMAL, reg.getRegType());
    }
}
