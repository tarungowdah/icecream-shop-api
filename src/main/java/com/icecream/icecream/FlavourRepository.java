package com.icecream.icecream;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface FlavourRepository extends JpaRepository<Flavour, Integer> {
    Optional<Flavour> findByName(String name);
}