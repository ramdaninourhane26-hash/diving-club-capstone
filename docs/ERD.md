```mermaid

erDiagram

&#x20;   DIVER {

&#x20;       int diver\_id PK

&#x20;       varchar full\_name

&#x20;       varchar email

&#x20;       varchar phone

&#x20;       date birth\_date

&#x20;       varchar client\_type

&#x20;       date membership\_date

&#x20;       varchar status

&#x20;   }



&#x20;   INSTRUCTOR {

&#x20;       int instructor\_id PK

&#x20;       varchar full\_name

&#x20;       varchar email

&#x20;       varchar instructor\_level

&#x20;       date qualification\_date

&#x20;       varchar qualification\_ref

&#x20;       varchar status

&#x20;   }



&#x20;   CERTIFICATION\_LEVEL {

&#x20;       int level\_id PK

&#x20;       varchar code

&#x20;       varchar organization

&#x20;       int configured\_max\_depth

&#x20;       int prerequisite\_level\_id FK

&#x20;   }



&#x20;   DIVER\_CERTIFICATION {

&#x20;       int diver\_cert\_id PK

&#x20;       int diver\_id FK

&#x20;       int level\_id FK

&#x20;       date date\_obtained

&#x20;       date expiration\_date

&#x20;       varchar status

&#x20;       varchar certificate\_ref

&#x20;   }



&#x20;   TRAINING\_ENROLLMENT {

&#x20;       int enrollment\_id PK

&#x20;       int diver\_id FK

&#x20;       int target\_level\_id FK

&#x20;       int instructor\_id FK

&#x20;       date start\_date

&#x20;       date end\_date

&#x20;       varchar status

&#x20;   }



&#x20;   TRAINING\_TEST {

&#x20;       int test\_id PK

&#x20;       int enrollment\_id FK

&#x20;       int instructor\_id FK

&#x20;       date test\_date

&#x20;       numeric score

&#x20;       varchar result

&#x20;   }



&#x20;   DIVE\_SITE {

&#x20;       int site\_id PK

&#x20;       varchar name

&#x20;       gps\_point coordinates

&#x20;       int site\_max\_depth

&#x20;       varchar difficulty

&#x20;       text\_array features

&#x20;   }



&#x20;   DIVE\_TRIP {

&#x20;       int trip\_id PK

&#x20;       int site\_id FK

&#x20;       int instructor\_id FK

&#x20;       timestamp trip\_date

&#x20;       varchar trip\_type

&#x20;       int target\_level\_id FK

&#x20;       int planned\_max\_depth

&#x20;       int capacity

&#x20;       varchar status

&#x20;   }



&#x20;   DIVE\_PARTICIPANT {

&#x20;       int participant\_id PK

&#x20;       int trip\_id FK

&#x20;       int diver\_id FK

&#x20;       varchar booking\_status

&#x20;       timestamp booked\_at

&#x20;       varchar role

&#x20;       int buddy\_diver\_id FK

&#x20;       text\_array tags

&#x20;   }



&#x20;   EQUIPMENT {

&#x20;       int equipment\_id PK

&#x20;       varchar serial\_number

&#x20;       varchar equipment\_type

&#x20;       varchar condition

&#x20;       date last\_inspection\_date

&#x20;       date next\_inspection\_date

&#x20;   }



&#x20;   EQUIPMENT\_LOAN {

&#x20;       int loan\_id PK

&#x20;       int equipment\_id FK

&#x20;       int participant\_id FK

&#x20;       timestamp loan\_date

&#x20;       timestamp return\_date

&#x20;       varchar status

&#x20;   }



&#x20;   PAYMENT {

&#x20;       int payment\_id PK

&#x20;       int participant\_id FK

&#x20;       numeric amount

&#x20;       timestamp payment\_date

&#x20;       varchar payment\_method

&#x20;       varchar payment\_status

&#x20;   }



&#x20;   DIVER ||--o{ DIVER\_CERTIFICATION : obtains

&#x20;   CERTIFICATION\_LEVEL ||--o{ DIVER\_CERTIFICATION : defines



&#x20;   CERTIFICATION\_LEVEL o|--o{ CERTIFICATION\_LEVEL : prerequisite



&#x20;   DIVER ||--o{ TRAINING\_ENROLLMENT : enrolls

&#x20;   CERTIFICATION\_LEVEL ||--o{ TRAINING\_ENROLLMENT : target\_level

&#x20;   INSTRUCTOR ||--o{ TRAINING\_ENROLLMENT : supervises



&#x20;   TRAINING\_ENROLLMENT ||--o{ TRAINING\_TEST : has

&#x20;   INSTRUCTOR ||--o{ TRAINING\_TEST : conducts



&#x20;   DIVE\_SITE ||--o{ DIVE\_TRIP : hosts

&#x20;   INSTRUCTOR ||--o{ DIVE\_TRIP : leads

&#x20;   CERTIFICATION\_LEVEL o|--o{ DIVE\_TRIP : target\_level



&#x20;   DIVE\_TRIP ||--o{ DIVE\_PARTICIPANT : includes

&#x20;   DIVER ||--o{ DIVE\_PARTICIPANT : participates

&#x20;   DIVER o|--o{ DIVE\_PARTICIPANT : buddy



&#x20;   EQUIPMENT ||--o{ EQUIPMENT\_LOAN : loaned\_in

&#x20;   DIVE\_PARTICIPANT ||--o{ EQUIPMENT\_LOAN : receives



&#x20;   DIVE\_PARTICIPANT ||--o| PAYMENT : has

```

