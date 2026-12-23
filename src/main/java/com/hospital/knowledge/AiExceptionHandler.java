package com.hospital.knowledge;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.util.HashMap;
import java.util.Map;

/**
 * AI 助手接口专用异常处理：
 * /assistant/ask 是 AJAX + JSON 接口，如果落到全局异常处理器会返回 HTML 页面，
 * 前端 r.json() 解析失败只能显示"网络异常"。这里统一返回 JSON，且优先级高于全局处理器。
 */
@Order(Ordered.HIGHEST_PRECEDENCE)
@RestControllerAdvice(assignableTypes = AiController.class)
public class AiExceptionHandler {

    @ExceptionHandler(Exception.class)
    public Map<String, String> handle(Exception e) {
        Map<String, String> result = new HashMap<>();
        result.put("answer", "小医暂时无法回答这个问题，请稍后再试，或到门诊大厅导诊台咨询。");
        result.put("matched", "");
        return result;
    }
}
