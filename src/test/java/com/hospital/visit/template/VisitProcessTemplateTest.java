package com.hospital.visit.template;

import com.hospital.visit.VisitRecord;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 【单元测试】模板方法：验证流程骨架的环节序列、顺序约束与钩子差异。
 * 子类无法改动骨架，故测试重点在"顺序错误是否被拦住"与"钩子是否生效"。
 */
@DisplayName("就诊流程模板单元测试")
class VisitProcessTemplateTest {

    private VisitProcessTemplate general;
    private VisitProcessTemplate specialist;
    private VisitProcessTemplate emergency;
    private VisitRecord record;

    @BeforeEach
    void setUp() {
        general = new GeneralVisitProcess();
        specialist = new SpecialistVisitProcess();
        emergency = new EmergencyVisitProcess();
        record = new VisitRecord();
    }

    @Test
    @DisplayName("钩子差异：普通/急诊无检查环节，专家门诊含检查")
    void stepsDependOnHook() {
        List<VisitStep> g = general.steps();
        List<VisitStep> s = specialist.steps();
        List<VisitStep> e = emergency.steps();

        assertEquals(4, g.size());
        assertFalse(g.contains(VisitStep.EXAM));
        assertEquals(5, s.size());
        assertEquals(VisitStep.EXAM, s.get(2));
        assertEquals(4, e.size());
        assertFalse(e.contains(VisitStep.EXAM));

        // 急诊优先处置，其余不优先
        assertTrue(emergency.isPriority());
        assertFalse(general.isPriority());
    }

    @Test
    @DisplayName("按骨架顺序推进：四个环节依次通过，最终 nextStep 为空")
    void advanceInOrder() {
        assertEquals(VisitStep.SIGN_IN, general.nextStep(record));
        general.advance(record, VisitStep.SIGN_IN, null, null);
        assertNotNull(record.getSignInTime());

        general.advance(record, VisitStep.INQUIRY, null, null);
        general.advance(record, VisitStep.PRESCRIBE, "上呼吸道感染", "连花清瘟胶囊");
        general.advance(record, VisitStep.FINISH, null, null);

        assertNotNull(record.getFinishTime());
        assertEquals("上呼吸道感染", record.getDiagnosis());
        assertEquals("连花清瘟胶囊", record.getPrescription());
        assertNull(general.nextStep(record));
        assertEquals("已全部完成", general.currentProgress(record));
    }

    @Test
    @DisplayName("专家流程必须经过检查环节，跳过则被模板拒绝")
    void specialistRequiresExam() {
        specialist.advance(record, VisitStep.SIGN_IN, null, null);
        specialist.advance(record, VisitStep.INQUIRY, null, null);
        // 当前应执行检查，直接跳到开方
        IllegalStateException e = assertThrows(IllegalStateException.class,
                () -> specialist.advance(record, VisitStep.PRESCRIBE, "诊断", "处方"));
        assertTrue(e.getMessage().contains("流程顺序错误"), e.getMessage());
        assertTrue(e.getMessage().contains("检查"), e.getMessage());

        specialist.advance(record, VisitStep.EXAM, null, null);
        assertNotNull(record.getExamTime());
        specialist.advance(record, VisitStep.PRESCRIBE, "骨折", "石膏固定");
        specialist.advance(record, VisitStep.FINISH, null, null);
        assertNull(specialist.nextStep(record));
    }

    @Test
    @DisplayName("越级推进被拒绝：未签到直接问诊")
    void rejectSkipAhead() {
        IllegalStateException e = assertThrows(IllegalStateException.class,
                () -> general.advance(record, VisitStep.FINISH, null, null));
        assertTrue(e.getMessage().contains("流程顺序错误"));
        assertNull(record.getFinishTime());
    }

    @Test
    @DisplayName("开方环节必须填写诊断，空诊断抛出参数异常")
    void prescriptionRequiresDiagnosis() {
        general.advance(record, VisitStep.SIGN_IN, null, null);
        general.advance(record, VisitStep.INQUIRY, null, null);
        IllegalArgumentException e = assertThrows(IllegalArgumentException.class,
                () -> general.advance(record, VisitStep.PRESCRIBE, "  ", null));
        assertEquals("开方环节必须填写诊断", e.getMessage());
        assertNull(record.getPrescribeTime());
    }

    @Test
    @DisplayName("流程已完成后继续推进被拒绝")
    void rejectAfterFinished() {
        general.advance(record, VisitStep.SIGN_IN, null, null);
        general.advance(record, VisitStep.INQUIRY, null, null);
        general.advance(record, VisitStep.PRESCRIBE, "高血压", "硝苯地平");
        general.advance(record, VisitStep.FINISH, null, null);

        IllegalStateException e = assertThrows(IllegalStateException.class,
                () -> general.advance(record, VisitStep.FINISH, null, null));
        assertEquals("就诊流程已全部完成", e.getMessage());
    }

    @Test
    @DisplayName("进度描述跟随当前环节变化")
    void progressText() {
        assertEquals("下一环节：签到", general.currentProgress(record));
        general.advance(record, VisitStep.SIGN_IN, null, null);
        assertEquals("下一环节：问诊", general.currentProgress(record));
        assertEquals("普通门诊流程（无检查环节）", general.describe());
        assertEquals("专家门诊流程（含检查环节）", specialist.describe());
    }
}
