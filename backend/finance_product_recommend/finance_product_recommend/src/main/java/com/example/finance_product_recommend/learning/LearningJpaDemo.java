package com.example.finance_product_recommend.learning;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

@Component
@Profile("learning")
public class LearningJpaDemo implements ApplicationRunner {

    private final LearningNoteRepository repository;

    public LearningJpaDemo(LearningNoteRepository repository) {
        this.repository = repository;
    }

    @Override
    public void run(ApplicationArguments args) {
        LearningNote saved = repository.save(new LearningNote("Java에서 저장한 메모"));

        LearningNote found = repository.findById(saved.getId()).orElseThrow();

        System.out.printf(
            "JPA 조회 성공: id=%d, content=%s%n",
            found.getId(),
            found.getContent()
        );

    }
}
