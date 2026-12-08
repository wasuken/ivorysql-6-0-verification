SELECT DECODE(1,1,'one','other'), NVL(NULL,'fallback'), NVL2('x','notnull','null') FROM DUAL;
